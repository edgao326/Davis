import AppKit
import DavisCore
import DavisPlot
import SwiftUI

/// Actions exposed by the focused figure editor to menus and shortcuts.
public struct FigureActions {
    public var zoomIn: () -> Void = {}
    public var zoomOut: () -> Void = {}
    public var zoomToFit: () -> Void = {}
    public var rescaleAll: () -> Void = {}
}

/// SwiftUI wrapper for `FigureCanvasNSView`.
public struct FigureCanvasRepresentable: NSViewRepresentable {
    let figureID: UUID
    let project: ProjectModel
    let workspace: WorkspaceModel
    let selection: CanvasSelection
    let revision: Int
    let onReady: (FigureCanvasNSView) -> Void

    public final class Coordinator {
        fileprivate var isDismantled = false
    }

    public func makeCoordinator() -> Coordinator { Coordinator() }

    public func makeNSView(context: Context) -> FigureCanvasNSView {
        let view = FigureCanvasNSView(
            figureID: figureID, project: project, workspace: workspace, selection: selection)
        let coordinator = context.coordinator
        DispatchQueue.main.async { [weak view] in
            guard let view, !coordinator.isDismantled else { return }
            onReady(view)
        }
        return view
    }

    public func updateNSView(_ nsView: FigureCanvasNSView, context: Context) {
        nsView.rebuildSceneIfNeeded()
        nsView.needsDisplay = true
    }

    public static func dismantleNSView(_ nsView: FigureCanvasNSView, coordinator: Coordinator) {
        coordinator.isDismantled = true
        nsView.onBeginTextEdit = nil
        nsView.onContextMenu = nil
    }
}

/// Complete figure editor: breadcrumb + AppKit canvas + inline text editor (UI §8, part-3 M5).
public struct FigureEditorView: View {
    let figureID: UUID
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

    @State private var selection = CanvasSelection()
    @State private var canvasRef: FigureCanvasNSView?
    @State private var editingElement: ElementRef?
    @State private var editingRect: CGRect = .zero
    @State private var editingText: String = ""

    public init(figureID: UUID, workspace: WorkspaceModel, project: ProjectModel) {
        self.figureID = figureID
        self.workspace = workspace
        self.project = project
    }

    public var body: some View {
        let _ = project.revision
        if project.state.figures[figureID]?.plot3D != nil {
            Plot3DEditor(figureID: figureID, workspace: workspace, project: project)
        } else {
            editor2D
        }
    }

    private var editor2D: some View {
        VStack(spacing: 0) {
            figureTools
            if let fig = project.state.figures[figureID] {
                FigureBreadcrumb(figure: fig, selection: selection) { ref in
                    workspace.figureSelection = ref
                    canvasRef?.needsDisplay = true
                }
            }
            ZStack(alignment: .topLeading) {
                FigureCanvasRepresentable(
                    figureID: figureID,
                    project: project,
                    workspace: workspace,
                    selection: selection,
                    revision: project.revision
                ) { canvas in
                    canvasRef = canvas
                    canvas.onBeginTextEdit = { el, rect in
                        beginTextEdit(el, rect: rect)
                    }
                    canvas.onContextMenu = { [weak canvas] _, _ in
                        figureContextMenu(window: canvas?.window)
                    }
                    installActions(canvas)
                }

                if editingElement != nil {
                    InPlaceTextEditor(
                        text: $editingText,
                        rect: editingRect,
                        onCommit: commitTextEdit,
                        onCancel: { editingElement = nil })
                }
            }
            .clipped()
        }
        .onAppear {
            selection.select(workspace.figureSelection)
            if let canvasRef { installActions(canvasRef) }
        }
        .onChange(of: workspace.activeItem) {
            if let canvasRef { installActions(canvasRef) }
        }
        .onChange(of: workspace.figureSelection) {
            if selection.element != workspace.figureSelection {
                selection.select(workspace.figureSelection)
                canvasRef?.needsDisplay = true
            }
        }
        .onChange(of: workspace.activeTool) {
            if let canvasRef {
                workspace.hint = canvasRef.activeTool.hint
                canvasRef.needsDisplay = true
            }
        }
    }

    private var figureTools: some View {
        let binding = Binding<CanvasToolKind>(
            get: { workspace.activeTool },
            set: { tool in
                workspace.focusFigure(figureID)
                CommandRegistry.run(
                    tool.commandID, registry: .standard,
                    context: CommandContext(project: project, workspace: workspace, window: canvasRef?.window))
            }
        )
        return HStack {
            ViewThatFits(in: .horizontal) {
                Picker(String(localized: "Figure Tools"), selection: binding) {
                    toolOptions
                }
                .pickerStyle(.segmented)
                .labelStyle(.iconOnly)
                .labelsHidden()
                .fixedSize()

                Picker(String(localized: "Figure Tools"), selection: binding) { toolOptions }
                    .labelsHidden()
            }
            .controlSize(.small)
            .help(String(localized: "Figure Tools"))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, DS.Space.s)
        .padding(.vertical, DS.Space.xs)
        .background(DS.controlBackground)
    }

    private var toolOptions: some View {
        ForEach(CanvasToolKind.toolbarTools) { tool in
            Label(tool.title, systemImage: tool.symbol)
                .help(tool.title)
                .tag(tool)
        }
    }

    private func figureContextMenu(window: NSWindow?) -> NSMenu {
        let context = CommandContext(project: project, workspace: workspace, window: window)
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(contextMenuItem("figure.addLinearFit", context: context))
        let quickFitIDs = [
            "analysis.quickFit.poly",
            "analysis.quickFit.expDecay", "analysis.quickFit.expDecay2",
            "analysis.quickFit.expDecay3", "analysis.quickFit.expGrowth",
            "analysis.quickFit.boltzmann", "analysis.quickFit.gauss",
            "analysis.quickFit.gaussAmp", "analysis.quickFit.lorentz",
        ]
        let quickItem = NSMenuItem(title: String(localized: "Quick Fit"), action: nil, keyEquivalent: "")
        let quickMenu = NSMenu()
        quickMenu.autoenablesItems = false
        for id in quickFitIDs { quickMenu.addItem(contextMenuItem(id, context: context)) }
        quickItem.submenu = quickMenu
        menu.addItem(quickItem)
        menu.addItem(contextMenuItem("analysis.fit.multipeak", context: context))
        menu.addItem(contextMenuItem("analysis.fit.wizard", context: context))
        menu.addItem(contextMenuItem("analysis.fit.custom", context: context))
        menu.addItem(.separator())
        menu.addItem(contextMenuItem("figure.rescale", context: context))
        return menu
    }

    private func contextMenuItem(_ id: String, context: CommandContext) -> NSMenuItem {
        let registry = CommandRegistry.standard
        let item = NSMenuItem(
            title: registry.command(id)?.title ?? id,
            action: #selector(MenuAction.run(_:)),
            keyEquivalent: "")
        let action = MenuAction(id: id) {
            CommandRegistry.run(id, registry: registry, context: context)
        }
        item.representedObject = action
        item.target = action
        item.isEnabled = registry.command(id)?.isEnabled(context).isEnabled ?? false
        return item
    }

    private func installActions(_ canvas: FigureCanvasNSView) {
        guard workspace.activeItem == .figure(figureID) else { return }
        var actions = FigureActions()
        actions.zoomIn = { [weak canvas] in canvas?.zoomIn() }
        actions.zoomOut = { [weak canvas] in canvas?.zoomOut() }
        actions.zoomToFit = { [weak canvas] in canvas?.zoomToFit() }
        actions.rescaleAll = { [weak canvas] in canvas?.rescaleAllAxes() }
        workspace.figureActions = actions
        workspace.hint = canvas.activeTool.hint
    }

    private func beginTextEdit(_ element: ElementRef, rect: CGRect) {
        guard let fig = project.state.figures[figureID] else { return }
        switch element {
        case .layerTitle(let lid):
            editingText = fig.layers.first(where: { $0.id == lid })?.title ?? ""
        case .axisTitle(let lid, let pos):
            if let layer = fig.layers.first(where: { $0.id == lid }) {
                switch pos {
                case .bottom: editingText = layer.bottom.title
                case .left: editingText = layer.left.title
                case .top: editingText = layer.top.title
                case .right: editingText = layer.right.title
                }
            }
        case .annotation(let lid, let aid):
            if let layer = fig.layers.first(where: { $0.id == lid }),
                case .text(let t) = layer.annotations.first(where: { $0.id == aid })
            {
                editingText = t.text
            }
        default:
            return
        }
        editingRect = rect
        editingElement = element
    }

    private func commitTextEdit() {
        guard let element = editingElement else { return }
        let newText = editingText
        editingElement = nil
        _ = project.perform(String(localized: "Edit Text")) { state in
            guard var fig = state.figures[figureID] else { return }
            switch element {
            case .layerTitle(let lid):
                if let idx = fig.layers.firstIndex(where: { $0.id == lid }) {
                    fig.layers[idx].title = newText
                }
            case .axisTitle(let lid, let pos):
                try state.updateAxis(figure: figureID, layer: lid, edge: pos) { axis in
                    axis.title = newText
                }
                return
            case .annotation(let lid, let aid):
                if let lIdx = fig.layers.firstIndex(where: { $0.id == lid }),
                    let aIdx = fig.layers[lIdx].annotations.firstIndex(where: { $0.id == aid }),
                    case .text(var t) = fig.layers[lIdx].annotations[aIdx]
                {
                    t.text = newText
                    fig.layers[lIdx].annotations[aIdx] = .text(t)
                }
            default:
                break
            }
            fig.revision &+= 1
            state.figures[figureID] = fig
        }
    }
}

import DavisCore
import SwiftUI

/// One document window (UI §3): sidebar │ detail, right inspector column,
/// bottom results panel, status bar. All mutations go through
/// `ProjectModel.perform` or commands.
public struct ProjectWindow: View {
    let document: DavisDocument
    /// Snapshot scenes can open the palette with a query pre-filled.
    let paletteQuery: String
    @State var palettePresented = false
    @State var tutorialRunner: TutorialRunner?
    @Environment(\.openWindow) private var openWindow

    public init(
        document: DavisDocument,
        paletteQuery: String? = nil,
        tutorialRunner: TutorialRunner? = nil
    ) {
        self.document = document
        self.paletteQuery = paletteQuery ?? ""
        _palettePresented = State(initialValue: paletteQuery != nil)
        let resolvedRunner: TutorialRunner? =
            tutorialRunner
            ?? document.activeTutorialID.flatMap { TutorialCatalog.tutorial(id: $0) }
                .map { TutorialRunner(tutorial: $0) }
        _tutorialRunner = State(initialValue: resolvedRunner)
    }

    var project: ProjectModel { document.project }
    var workspace: WorkspaceModel { document.workspace }

    var context: CommandContext {
        CommandContext(
            project: project, workspace: workspace,
            window: document.window,
            showPalette: { palettePresented = true },
            openShortcuts: { openWindow(id: "keyboard-shortcuts") })
    }

    public var body: some View {
        NavigationSplitView(
            columnVisibility: sidebarVisibility,
            sidebar: {
                SidebarView(
                    workspace: workspace, project: project,
                    onNew: { run("file.newTable") }
                )
                .navigationSplitViewColumnWidth(
                    min: DS.Size.sidebarMin, ideal: DS.Size.sidebar, max: DS.Size.sidebarMax)
            },
            detail: {
                VStack(spacing: 0) {
                    if let runner = tutorialRunner {
                        GuideBar(
                            runner: runner,
                            project: project,
                            workspace: workspace,
                            onClose: { tutorialRunner = nil })
                    }
                    EditorArea(
                        workspace: workspace, project: project,
                        onNew: { run("file.newTable") },
                        onImport: { run("file.importData") },
                        onClose: { node, pane in
                            TabClosing.request(node, pane: pane, project: project, workspace: workspace, window: document.window)
                        })
                    if workspace.panelVisible {
                        PanelView(workspace: workspace, project: project)
                    }
                    StatusBar(workspace: workspace, project: project)
                }
            }
        )
        .inspector(isPresented: inspectorVisible) {
            InspectorHost(workspace: workspace, project: project)
                .inspectorColumnWidth(
                    min: DS.Size.inspectorMin, ideal: DS.Size.inspector, max: DS.Size.inspectorMax)
        }
        .overlay(alignment: .top) {
            if palettePresented {
                CommandPalette(
                    presented: $palettePresented,
                    context: context, query: paletteQuery
                )
                .padding(.top, DS.Size.paletteTop)
            }
        }
        .sheet(item: importBinding) { model in
            ImportSheet(
                model: model,
                onCancel: { workspace.importModel = nil },
                onImport: {
                    let target: UUID?
                    if case .table(let id)? = workspace.activeItem {
                        target = id
                    } else {
                        target = nil
                    }
                    var affected: [UUID] = []
                    _ = project.perform(String(localized: "Import Data")) { state in
                        affected = try model.apply(to: &state, targetTable: target)
                    }
                    if let first = affected.first {
                        workspace.open(.table(first), state: project.state)
                        tutorialRunner?.events.importedTable = true
                        tutorialRunner?.evaluate(
                            state: project.state,
                            workspace: workspace.workspaceState())
                    }
                    workspace.importModel = nil
                })
        }
        .sheet(item: imageImportBinding) { model in
            ImageImportSheet(
                model: model,
                onCancel: { workspace.imageImportModel = nil },
                onImport: {
                    var created: UUID?
                    _ = project.perform(String(localized: "Import Image as Matrix")) { state in
                        created = try model.apply(to: &state)
                    }
                    if let id = created {
                        workspace.open(.matrix(id), state: project.state)
                    }
                    workspace.imageImportModel = nil
                })
        }
        .sheet(isPresented: Binding(
            get: { workspace.surfaceFunctionPresented },
            set: { workspace.surfaceFunctionPresented = $0 })
        ) {
            SurfaceFunctionSheet { spec in
                CommandDefinitions.createPlot3D(.function(spec), name: String(localized: "Function Surface"), context: context)
            }
        }
        .functionCurvePresentation(context)
        .background(WindowAccessor(document: document))
        .toolbar { toolbar }
        .toolbarBackgroundVisibility(.visible, for: .windowToolbar)
        .focusedSceneValue(\.commandContext, context)
        .onAppear {
            CommandRunner.registerContext(for: document) { context }
            if !document.pendingImportURLs.isEmpty {
                let urls = document.pendingImportURLs
                document.pendingImportURLs = []
                DispatchQueue.main.async {
                    CommandHelpers.presentImport(urls: urls, workspace: workspace)
                }
            } else if document.pendingImportSheet {
                document.pendingImportSheet = false
                DispatchQueue.main.async {
                    run("file.importData")
                }
            }
        }
        .onDisappear { CommandRunner.unregisterContext(for: document) }
        .onChange(of: project.revision) { _, _ in
            tutorialRunner?.evaluate(
                state: project.state,
                workspace: workspace.workspaceState())
        }
    }

    private var sidebarVisibility: Binding<NavigationSplitViewVisibility> {
        Binding(
            get: { workspace.sidebarVisible ? .doubleColumn : .detailOnly },
            set: { workspace.sidebarVisible = $0 != .detailOnly })
    }

    private var inspectorVisible: Binding<Bool> {
        Binding(
            get: { workspace.inspectorVisible },
            set: { workspace.inspectorVisible = $0 })
    }

    private var importBinding: Binding<ImportPreviewModel?> {
        Binding(
            get: { workspace.importModel },
            set: { workspace.importModel = $0 })
    }

    private var imageImportBinding: Binding<ImageImportModel?> {
        Binding(
            get: { workspace.imageImportModel },
            set: { workspace.imageImportModel = $0 })
    }

    private func run(_ id: String) {
        CommandRegistry.run(
            id, registry: CommandRegistry.standard,
            context: context)
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) { createMenu }
        toolbarGroupSpacer
        ToolbarItem(placement: .primaryAction) { projectActions.labelStyle(.iconOnly) }
        toolbarGroupSpacer
        if case .table = workspace.activeItem {
            ToolbarItem(placement: .primaryAction) { StatisticsToolbarMenu(context: context) }
        } else if case .figure(let id) = workspace.activeItem, project.state.figures[id]?.plot3D == nil {
            ToolbarItem(placement: .primaryAction) { figureTools }
            toolbarGroupSpacer
        }
        ToolbarItem(placement: .primaryAction) { exportMenu }
        toolbarGroupSpacer
        ToolbarItem(placement: .primaryAction) { windowActions.labelStyle(.iconOnly) }
    }

    @ToolbarContentBuilder private var toolbarGroupSpacer: some ToolbarContent {
        if #available(macOS 26.0, *) {
            ToolbarSpacer(.fixed, placement: .primaryAction)
        }
    }

    private var createMenu: some View {
        Menu {
            ForEach(
                CommandRegistry.standard.menuItems("File")
                    .filter { $0.submenus == ["New"] }, id: \.id
            ) { command in
                menuButton(command, title: command.paletteTitle)
            }
            if let command = CommandRegistry.standard.command("plot.gallery") {
                menuButton(command, title: String(localized: "New Plot…"), symbol: "chart.xyaxis.line")
            }
        } label: {
            Label(String(localized: "Create"), systemImage: "plus")
        }
        .help(String(localized: "Create a new project item"))
    }

    private var projectActions: some View {
        HStack(spacing: DS.Space.s) {
            Button {
                run("file.importData")
            } label: {
                Label(String(localized: "Import"), systemImage: "arrow.down.document")
            }
            .help(String(localized: "Import Data…"))
            Button {
                workspace.plotGalleryPresented.toggle()
            } label: {
                Label(String(localized: "Plot"), systemImage: "chart.xyaxis.line")
            }
            .help(String(localized: "Plot…"))
            .popover(
                isPresented: Binding(
                    get: { workspace.plotGalleryPresented },
                    set: { workspace.plotGalleryPresented = $0 })
            ) {
                PlotGalleryView(
                    table: activeTableForPlot,
                    selectedColumns: workspace.tableSelection?.selectedColumnIndices ?? [],
                    onDecayFit: CommandDefinitions.canPlotAndFitDecay(context) ? plotAndFitDecay : nil
                ) { kind in
                    workspace.plotGalleryPresented = false
                    CommandDefinitions.createPlotFromActiveTable(kind: kind, context: context)
                }
            }
            Menu {
                MenuSection(items: CommandRegistry.standard.menuItems("Analysis"), context: context)
            } label: {
                Label(String(localized: "Analyze"), systemImage: "waveform.path")
            }
            .menuIndicator(.hidden)
            .help(String(localized: "Open analysis tools for fitting and processing data"))
            .disabled(activeFigureIs3D)
        }
    }

    private var figureTools: some View {
        Picker(
            String(localized: "Tool"),
            selection: Binding(
                get: { workspace.activeTool },
                set: { workspace.activeTool = $0 })
        ) {
            ForEach(CanvasToolKind.toolbarTools) { tool in
                Label(tool.title, systemImage: tool.symbol)
                    .help(tool.title)
                    .tag(tool)
            }
        }
        .pickerStyle(.segmented)
        .labelStyle(.iconOnly)
        .labelsHidden()
        .help(String(localized: "Figure Tools"))
    }

    private var exportMenu: some View {
        Menu {
            ForEach(
                CommandRegistry.standard.menuItems("File")
                    .filter { $0.submenus == ["Export"] }, id: \.id
            ) { command in
                menuButton(command)
            }
        } label: {
            Label(String(localized: "Export"), systemImage: "square.and.arrow.up")
        }
        .menuIndicator(.hidden)
        .help(String(localized: "Export…"))
    }

    private var windowActions: some View {
        HStack(spacing: DS.Space.s) {
            Button {
                palettePresented = true
            } label: {
                Label(String(localized: "Quick Actions"), systemImage: "magnifyingglass")
            }
            .help(String(localized: "Quick Actions…"))
            Toggle(isOn: inspectorVisible) {
                Label(String(localized: "Inspector"), systemImage: "sidebar.right")
            }
            .toggleStyle(.button)
            .help(String(localized: "Show Inspector"))
        }
    }

    private var activeFigureIs3D: Bool {
        let _ = project.revision
        guard case .figure(let id) = workspace.activeItem else { return false }
        return project.state.figures[id]?.plot3D != nil
    }

    private func menuButton(_ command: AppCommand, title: String? = nil, symbol: String? = nil) -> some View {
        let availability = command.isEnabled(context)
        return Button {
            run(command.id)
        } label: {
            Label(title ?? command.title, systemImage: symbol ?? command.symbol ?? "circle")
        }
        .disabled(!availability.isEnabled)
        .help(disabledReason(availability) ?? title ?? command.title)
    }

    private var activeTableForPlot: DavisCore.Table? {
        if case .table(let tid) = workspace.activeItem {
            return project.state.tables[tid]
        }
        return project.state.tables.values.first
    }

    private func plotAndFitDecay() {
        workspace.plotGalleryPresented = false
        CommandDefinitions.plotAndFitDecay(context)
    }

    private func disabledReason(_ availability: CommandAvailability) -> String? {
        if case .disabled(let reason) = availability, !reason.isEmpty {
            return reason
        }
        return nil
    }
}

/// Captures the `NSWindow` a view lives in so commands can act on it.
struct WindowAccessor: NSViewRepresentable {
    weak var document: DavisDocument?

    final class Coordinator {
        weak var window: NSWindow?
        var observation: NSKeyValueObservation?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        NSView()
    }

    func updateNSView(_ view: NSView, context: Context) {
        let coordinator = context.coordinator
        DispatchQueue.main.async {
            guard let document, let window = view.window, coordinator.window !== window else { return }
            coordinator.window = window
            document.window = window
            let nativeDocument = window.windowController?.document as? NSDocument
            coordinator.observation = nativeDocument?.observe(\.fileModificationDate) { [weak document] _, _ in
                DispatchQueue.main.async { document?.acknowledgeSave() }
            }
        }
    }
}

/// The window's `CommandContext` for the menu system.
public struct CommandContextKey: FocusedValueKey {
    public typealias Value = CommandContext
}

extension FocusedValues {
    public var commandContext: CommandContext? {
        get { self[CommandContextKey.self] }
        set { self[CommandContextKey.self] = newValue }
    }
}

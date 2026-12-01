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
    @State private var compactFunctionBar = false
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
                .projectSplitPane()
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
                .projectSplitPane()
            }
        )
        .projectSplitPane()
        .inspector(isPresented: inspectorVisible) {
            InspectorHost(workspace: workspace, project: project)
                .projectSplitPane()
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
                    var affected: [UUID] = []
                    let action = model.isClipboard ? String(localized: "Paste with Preview") : String(localized: "Import Data")
                    let result = project.perform(action) { state in
                        affected = try model.apply(to: &state, targetTable: model.targetTableID)
                    }
                    if case .failure(let error) = result {
                        model.applyError = error.message
                        return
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
        .frame(minWidth: DS.Size.windowMinWidth, minHeight: DS.Size.windowMinHeight)
        .background(WindowAccessor(document: document))
        .onGeometryChange(for: Bool.self) { geometry in
            geometry.size.width <= DS.Size.windowMinWidth
        } action: { compactFunctionBar = $0 }
        .toolbar {
            FunctionBar(context: context, compact: compactFunctionBar)
        }
        .toolbarBackgroundVisibility(.visible, for: .windowToolbar)
        .focusedSceneValue(\.commandContext, context)
        .onAppear {
            PastePreviewClipboard.shared.startMonitoring()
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
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            PastePreviewClipboard.shared.refresh()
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

}

private extension View {
    func projectSplitPane() -> some View {
        frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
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

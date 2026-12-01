import DavisCore
import SwiftUI

/// The table editor: the grid plus the wiring to the workspace — the
/// selection publishes statistics and command availability, and the editor
/// installs the `TableActions` commands reach for (UI §7).
public struct TableEditorView: View {
    let tableID: UUID
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

    @State private var adapter: TableGridAdapter
    @State private var sheet: TableSheet?
    @State private var findQuery = ""
    @State private var replaceText = ""
    @State private var matchCase = false
    @State private var showReplace = false
    @State private var matchIndex = 0
    @State private var isEditing = false

    private var isEmpty: Bool {
        !(project.state.tables[tableID]?.columns.contains { $0.values.hasEntries() } ?? false)
    }

    public init(tableID: UUID, workspace: WorkspaceModel, project: ProjectModel) {
        self.tableID = tableID
        self.workspace = workspace
        self.project = project
        _adapter = State(
            initialValue: TableGridAdapter(
                tableID: tableID, project: project, workspace: workspace))
    }

    public var body: some View {
        let _ = project.revision
        let matches = currentMatches()
        VStack(spacing: 0) {
            if workspace.findBarVisible {
                FindReplaceBar(
                    query: $findQuery,
                    replacement: $replaceText,
                    matchCase: $matchCase,
                    showReplace: $showReplace,
                    matchCount: matches.count,
                    currentIndex: matches.isEmpty ? 0 : min(matchIndex, matches.count - 1),
                    onPrevious: { stepMatch(-1, in: matches) },
                    onNext: { stepMatch(1, in: matches) },
                    onReplace: { replaceCurrent(in: matches) },
                    onReplaceAll: { replaceAll() },
                    onClose: { workspace.findBarVisible = false })
            }
            GridEditorView(adapter: adapter, revision: project.revision) { grid in
                adapter.grid = grid
                grid.onEditingChanged = { isEditing = $0 }
                installActions()
                applyAnalysisSourceSelection()
            }
            .overlay {
                if isEmpty && !isEditing {
                    Text(String(localized: "Enter or paste data, or import a CSV"))
                        .font(DS.Fonts.body)
                        .foregroundStyle(DS.secondaryLabel)
                        .padding(DS.Space.s)
                        .background(DS.textBackground)
                        .allowsHitTesting(false)
                }
            }
        }
        .onChange(of: findQuery) {
            matchIndex = 0
            selectMatch(in: currentMatches())
        }
        .onChange(of: matchCase) {
            matchIndex = 0
            selectMatch(in: currentMatches())
        }
        .onAppear { installActions() }
        .onChange(of: workspace.analysisSourceSelection, initial: true) { _, _ in
            applyAnalysisSourceSelection()
        }
        .onDisappear { uninstallActions() }
        .onChange(of: workspace.sheetRequest) {
            if let request = workspace.sheetRequest, workspace.activeItem == .table(tableID) {
                if case .prepare(let selection) = request, selection.tableID != tableID { return }
                sheet = request
                workspace.sheetRequest = nil
            }
        }
        .sheet(item: sheetIdentity) { request in
            TableSheets(
                request: request, tableID: tableID,
                workspace: workspace, project: project)
        }
        .background(DS.textBackground)
        .onChange(of: adapter.rowCount) { updateHint() }
        .onAppear { updateHint() }
    }

    private func applyAnalysisSourceSelection() {
        guard let source = workspace.analysisSourceSelection, source.table == tableID,
            workspace.activeItem == .table(tableID), let grid = adapter.grid
        else { return }
        workspace.analysisSourceSelection = nil
        grid.selection = source.selection
        if let point = source.selection.activeCell { grid.scrollTo(point) }
    }

    private func currentMatches() -> [TableMatch] {
        guard workspace.findBarVisible, !findQuery.isEmpty,
            let table = project.state.tables[tableID]
        else { return [] }
        return FindReplaceEngine.findInTable(table, query: findQuery, matchCase: matchCase)
    }

    private func selectMatch(in matches: [TableMatch]) {
        guard !matches.isEmpty, let grid = adapter.grid else { return }
        let idx = max(0, min(matchIndex, matches.count - 1))
        matchIndex = idx
        let point = GridPoint(row: matches[idx].row, column: matches[idx].column)
        grid.selection = grid.selection.clicked(point)
        grid.scrollTo(point)
    }

    private func stepMatch(_ delta: Int, in matches: [TableMatch]) {
        guard !matches.isEmpty else { return }
        matchIndex = (matchIndex + delta + matches.count) % matches.count
        selectMatch(in: matches)
    }

    private func replaceCurrent(in matches: [TableMatch]) {
        guard !matches.isEmpty else { return }
        let idx = max(0, min(matchIndex, matches.count - 1))
        let match = matches[idx]
        let id = tableID
        let query = findQuery
        let replacement = replaceText
        let caseSensitive = matchCase
        _ = project.perform(String(localized: "Replace")) { state in
            _ = try FindReplaceEngine.replaceInTable(
                state: &state, tableID: id, match: match,
                query: query, replacement: replacement, matchCase: caseSensitive)
        }
        let updated = currentMatches()
        if !updated.isEmpty {
            matchIndex = idx % updated.count
            selectMatch(in: updated)
        }
    }

    private func replaceAll() {
        let id = tableID
        let query = findQuery
        let replacement = replaceText
        let caseSensitive = matchCase
        _ = project.perform(String(localized: "Replace All")) { state in
            _ = try FindReplaceEngine.replaceAllInTable(
                state: &state, tableID: id,
                query: query, replacement: replacement, matchCase: caseSensitive)
        }
        matchIndex = 0
    }

    /// `sheet` as an Identifiable for the `.sheet` modifier.
    private var sheetIdentity: Binding<SheetRequest?> {
        Binding(
            get: { sheet.map(SheetRequest.init) },
            set: { sheet = $0?.kind })
    }

    /// Keeps the status-bar hint in sync with the table's emptiness.
    private func updateHint() {
        if adapter.rowCount == 0 || adapter.columnCount == 0 {
            workspace.hint = String(localized: "Type, paste, or import data.")
        } else if workspace.hint
            == String(localized: "Type, paste, or import data.")
        {
            workspace.hint = ""
        }
    }

    private func installActions() {
        var actions = TableActions()
        let workspace = self.workspace
        let adapter = self.adapter
        if let preset = workspace.tableSelection, preset != adapter.grid?.selection {
            adapter.grid?.selection = preset
        }
        actions.copy = { cut in
            guard let grid = adapter.grid else { return }
            let text = adapter.copyText(of: grid.selection)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            PastePreviewClipboard.shared.refresh()
            if cut { adapter.gridDeleteSelection(grid) }
        }
        actions.paste = { transposed in
            adapter.grid?.pasteClipboard(transposed: transposed)
        }
        actions.selectAll = { adapter.grid?.selectAll() }
        actions.goToCell = { workspace.sheetRequest = .goToCell }
        actions.scrollTo = { point in
            guard let grid = adapter.grid else { return }
            grid.selection = grid.selection.clicked(point)
            grid.scrollTo(point)
        }
        actions.editFormula = { column in
            workspace.inspectorTab = "Format"
            workspace.inspectorVisible = true
            workspace.formulaFocus = column
        }
        actions.beginEdit = {
            guard let grid = adapter.grid,
                let cell = grid.selection.activeCell
            else { return }
            grid.beginEdit(at: cell)
        }
        workspace.tableActions = actions
        workspace.tableSelection = adapter.grid?.selection
        workspace.tableStatisticsSelections[tableID] = adapter.grid?.selection
    }

    private func uninstallActions() {
        workspace.tableStatisticsSelections[tableID] = nil
        if workspace.activeItem != .table(tableID) { return }
        workspace.tableActions = nil
        workspace.tableSelection = nil
        workspace.selectionStats = nil
    }
}

/// An Identifiable wrapper for the sheet request enum.
struct SheetRequest: Identifiable {
    let kind: TableSheet
    var id: TableSheet { kind }
}

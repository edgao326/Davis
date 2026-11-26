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
        GridEditorView(adapter: adapter, revision: project.revision) { grid in
            adapter.grid = grid
            installActions()
        }
        .onAppear { installActions() }
        .onDisappear { uninstallActions() }
        .onChange(of: workspace.sheetRequest) {
            if workspace.sheetRequest != nil {
                sheet = workspace.sheetRequest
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
            if cut { adapter.gridDeleteSelection(grid) }
        }
        actions.paste = { transposed in
            guard let grid = adapter.grid,
                let text = NSPasteboard.general.string(forType: .string),
                let cell = grid.selection.activeCell
            else { return }
            var rows = GridClipboard.parse(text)
            if transposed {
                let columns = rows.map { $0.count }.max() ?? 0
                rows = (0..<columns).map { c in
                    rows.map { $0[safe: c] ?? "" }
                }
            }
            adapter.grid(grid, paste: rows, at: cell)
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
    }

    private func uninstallActions() {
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

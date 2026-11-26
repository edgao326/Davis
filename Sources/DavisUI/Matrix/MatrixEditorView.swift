import AppKit
import DavisCore
import SwiftUI

/// Sheets presented by the matrix editor.
public enum MatrixSheet: String, Identifiable, Equatable {
    case dimensions
    case coordinates
    public var id: String { rawValue }
}

/// The matrix editor: compact-header grid wired to the workspace (UI §10).
public struct MatrixEditorView: View {
    let matrixID: UUID
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

    @State private var adapter: MatrixGridAdapter
    @State private var sheet: MatrixSheet?

    public init(matrixID: UUID, workspace: WorkspaceModel, project: ProjectModel) {
        self.matrixID = matrixID
        self.workspace = workspace
        self.project = project
        _adapter = State(
            initialValue: MatrixGridAdapter(
                matrixID: matrixID, project: project, workspace: workspace))
    }

    public var body: some View {
        let _ = project.revision
        GridEditorView(adapter: adapter, revision: project.revision) { grid in
            adapter.grid = grid
            installActions()
        }
        .onAppear { installActions() }
        .onDisappear { uninstallActions() }
        .onChange(of: workspace.matrixSheet) {
            if let requested = workspace.matrixSheet {
                sheet = requested
                workspace.matrixSheet = nil
            }
        }
        .sheet(item: $sheet) { request in
            MatrixSheets(request: request, matrixID: matrixID, project: project)
        }
        .background(DS.textBackground)
    }

    private func installActions() {
        var actions = TableActions()
        let adapter = self.adapter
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
                let columns = rows.map(\.count).max() ?? 0
                rows = (0..<columns).map { c in rows.map { $0[safe: c] ?? "" } }
            }
            adapter.grid(grid, paste: rows, at: cell)
        }
        actions.selectAll = { adapter.grid?.selectAll() }
        actions.beginEdit = {
            guard let grid = adapter.grid,
                let cell = grid.selection.activeCell
            else { return }
            grid.beginEdit(at: cell)
        }
        workspace.tableActions = actions
    }

    private func uninstallActions() {
        if workspace.activeItem != .matrix(matrixID) { return }
        workspace.tableActions = nil
        workspace.selectionStats = nil
    }
}

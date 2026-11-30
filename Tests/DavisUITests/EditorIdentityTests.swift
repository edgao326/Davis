import AppKit
import DavisCore
import DavisUI
import Testing

import class SwiftUI.NSHostingView

@Suite("EditorIdentityTests")
@MainActor
struct EditorIdentityTests {
    private func grid(in view: NSView) -> GridContainerView? {
        if let grid = view as? GridContainerView { return grid }
        return view.subviews.lazy.compactMap { grid(in: $0) }.first
    }

    @Test func switchingTablesInOnePaneShowsTheNewTable() throws {
        StandInEditors.register()
        var state = ProjectState()
        let first = NodeRef.table(try state.addTable(name: "First", rows: 3, columns: 4))
        let second = NodeRef.table(try state.addTable(name: "Second", rows: 5, columns: 2))
        let project = ProjectModel(state: state)
        let workspace = WorkspaceModel()
        workspace.open(first, state: state)
        let host = NSHostingView(rootView: EditorRegistry.editor(for: first, project: project, workspace: workspace))
        host.frame = CGRect(x: 0, y: 0, width: 500, height: 400)
        host.layoutSubtreeIfNeeded()
        #expect((try #require(grid(in: host)).dataSource as? TableGridAdapter)?.tableID == first.id)

        workspace.open(second, state: state)
        host.rootView = EditorRegistry.editor(for: second, project: project, workspace: workspace)
        host.layoutSubtreeIfNeeded()
        #expect((try #require(grid(in: host)).dataSource as? TableGridAdapter)?.tableID == second.id)
    }

    @Test func switchingMatricesInOnePaneShowsTheNewMatrix() throws {
        StandInEditors.register()
        var state = ProjectState()
        let first = NodeRef.matrix(try state.addMatrix(name: "A", rows: 2, columns: 2))
        let second = NodeRef.matrix(try state.addMatrix(name: "B", rows: 4, columns: 3))
        let project = ProjectModel(state: state)
        let workspace = WorkspaceModel()
        workspace.open(first, state: state)
        let host = NSHostingView(rootView: EditorRegistry.editor(for: first, project: project, workspace: workspace))
        host.frame = CGRect(x: 0, y: 0, width: 500, height: 400)
        host.layoutSubtreeIfNeeded()
        #expect(try #require(grid(in: host)).dataSource?.rowCount == 2)

        workspace.open(second, state: state)
        host.rootView = EditorRegistry.editor(for: second, project: project, workspace: workspace)
        host.layoutSubtreeIfNeeded()
        #expect(try #require(grid(in: host)).dataSource?.rowCount == 4)
    }
}

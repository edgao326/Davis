import AppKit
import DavisCore
import Testing

@testable import DavisUI

@Suite("MatrixGridMenuTests")
@MainActor
struct MatrixGridMenuTests {
    @Test func rightClickingTheRowGutterOffersRowEditing() throws {
        var state = ProjectState()
        let id = try state.addMatrix(name: "M", rows: 4, columns: 3)
        let project = ProjectModel(state: state)
        let workspace = WorkspaceModel()
        let adapter = MatrixGridAdapter(matrixID: id, project: project, workspace: workspace)
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 400, height: 300),
            styleMask: [.titled], backing: .buffered, defer: true)
        let grid = GridContainerView(frame: CGRect(x: 0, y: 0, width: 400, height: 300))
        window.contentView = grid
        grid.dataSource = adapter
        grid.delegate = adapter
        grid.reloadData()
        grid.layoutSubtreeIfNeeded()

        let gutter = grid.gutter
        let local = CGPoint(x: gutter.bounds.midX, y: grid.metrics.rect(forRow: 2).midY)
        let event = try #require(
            NSEvent.mouseEvent(
                with: .rightMouseDown, location: gutter.convert(local, to: nil),
                modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        let menu = try #require(gutter.menu(for: event))
        #expect(menu.items.map(\.title).contains("Insert Rows"))
        #expect(grid.selection.contains(row: 2))
        #expect(workspace.matrixSelection == grid.selection)
    }
}

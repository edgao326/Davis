import DavisCore
import Foundation
import class SwiftUI.NSHostingView
import Testing

@testable import DavisUI

private func makeState() throws -> (ProjectState, UUID, UUID, UUID) {
    var state = ProjectState()
    let table = try state.addTable(name: "Table1", rows: 5, columns: 2)
    let matrix = try state.addMatrix(name: "Matrix1")
    let note = try state.addNote(name: "Notes")
    return (state, table, matrix, note)
}

@Test func openAddsAndActivatesTab() throws {
    let (state, table, _, _) = try makeState()
    let ws = WorkspaceModel()
    ws.open(.table(table), state: state)
    #expect(ws.panes[0].tabs == [.table(table)])
    #expect(ws.panes[0].activeTab == .table(table))
    #expect(ws.activeItem == .table(table))
    #expect(ws.selection == .table(table))
}

@Test func openExistingTabReactivatesNotDuplicates() throws {
    let (state, table, matrix, _) = try makeState()
    let ws = WorkspaceModel()
    ws.open(.table(table), state: state)
    ws.open(.matrix(matrix), state: state)
    ws.open(.table(table), state: state)
    #expect(ws.panes[0].tabs == [.table(table), .matrix(matrix)])
    #expect(ws.activeItem == .table(table))
}

@Test func openInSplitCreatesSecondPane() throws {
    let (state, table, matrix, _) = try makeState()
    let ws = WorkspaceModel()
    ws.open(.table(table), state: state)
    ws.openInSplit(.matrix(matrix), state: state)
    #expect(ws.splitVisible)
    #expect(ws.panes.count == 2)
    #expect(ws.panes[1].activeTab == .matrix(matrix))
    #expect(ws.focusedPane == 1)
}

@Test func closeTabActivatesNeighbor() throws {
    let (state, table, matrix, note) = try makeState()
    let ws = WorkspaceModel()
    ws.open(.table(table), state: state)
    ws.open(.matrix(matrix), state: state)
    ws.open(.note(note), state: state)
    ws.closeTab(.matrix(matrix), pane: 0)
    #expect(ws.panes[0].tabs == [.table(table), .note(note)])
    #expect(ws.panes[0].activeTab == .note(note))
}

@Test func closeSplitMergesTabsIntoSurvivingPane() throws {
    let (state, table, matrix, _) = try makeState()
    let ws = WorkspaceModel()
    ws.open(.table(table), state: state)
    ws.openInSplit(.matrix(matrix), state: state)
    ws.focusedPane = 0
    ws.closeSplit()
    #expect(!ws.splitVisible)
    #expect(ws.panes.count == 1)
    #expect(ws.panes[0].tabs == [.table(table), .matrix(matrix)])
}

@MainActor
@Test func closingLastSplitTabLetsStaleTabStripRedraw() throws {
    var state = ProjectState()
    let table = NodeRef.table(try state.addTable(name: "Table"))
    let figure = NodeRef.figure(try state.addFigure(name: "Figure"))
    let project = ProjectModel(state: state)
    let ws = WorkspaceModel()
    ws.open(table, state: state)
    ws.openInSplit(figure, state: state)
    let strip = TabStrip(workspace: ws, pane: 1, project: project, onNew: {}, onClose: { _, _ in })
    let host = NSHostingView(rootView: strip)
    #expect(host.fittingSize.height == DS.Size.tabBar)

    ws.closeTab(figure, pane: 1)
    host.rootView = strip
    #expect(host.fittingSize.height == 0)
    #expect(!ws.splitVisible)
    #expect(ws.activeItem == table)

    ws.activateTab(figure, pane: 1)
    ws.moveTab(figure, pane: 1, to: 0)
    #expect(ws.focusedPane == 0)
    #expect(ws.activeItem == table)
}

@Test func cycleTabsWraps() throws {
    let (state, table, matrix, note) = try makeState()
    let ws = WorkspaceModel()
    ws.open(.table(table), state: state)
    ws.open(.matrix(matrix), state: state)
    ws.open(.note(note), state: state)
    ws.activateTab(.table(table), pane: 0)
    ws.selectNextTab()
    #expect(ws.activeItem == .matrix(matrix))
    ws.selectPreviousTab()
    ws.selectPreviousTab()
    #expect(ws.activeItem == .note(note))
}

@Test func moveToOtherPaneRelocatesTab() throws {
    let (state, table, matrix, _) = try makeState()
    let ws = WorkspaceModel()
    ws.open(.table(table), state: state)
    ws.openInSplit(.matrix(matrix), state: state)
    ws.moveToOtherPane(.matrix(matrix), pane: 1)
    // Moving the last tab out of a pane collapses the split.
    #expect(!ws.splitVisible)
    #expect(ws.panes.count == 1)
    #expect(ws.panes[0].tabs.contains(.matrix(matrix)))
    #expect(ws.panes[0].tabs.contains(.table(table)))
}

@Test func moveToOtherPaneKeepsSplitWhenSourceKeepsTabs() throws {
    let (state, table, matrix, note) = try makeState()
    let ws = WorkspaceModel()
    ws.open(.table(table), state: state)
    ws.openInSplit(.matrix(matrix), state: state)
    ws.open(.note(note), in: 1, state: state)
    ws.moveToOtherPane(.matrix(matrix), pane: 1)
    #expect(ws.splitVisible)
    #expect(ws.panes.count == 2)
    #expect(ws.panes[0].tabs.contains(.matrix(matrix)))
    #expect(ws.panes[0].activeTab == .matrix(matrix))
    #expect(ws.panes[1].tabs == [.note(note)])
}

@Test func pruneTabsDropsDeletedItems() throws {
    var (state, table, _, note) = try makeState()
    let ws = WorkspaceModel()
    ws.open(.table(table), state: state)
    ws.open(.note(note), state: state)
    try state.delete(.note(note))
    ws.pruneTabs(state: state)
    #expect(ws.panes[0].tabs == [.table(table)])
    #expect(ws.selection != .note(note))
}

@Test func workspaceStateRoundTripsThroughCodable() throws {
    let (state, table, matrix, _) = try makeState()
    let ws = WorkspaceModel()
    ws.open(.table(table), state: state)
    ws.openInSplit(.matrix(matrix), state: state)
    ws.expandedNodes = [state.rootFolder]
    let data = try JSONEncoder().encode(ws.workspaceState())
    let decoded = try JSONDecoder().decode(WorkspaceState.self, from: data)
    #expect(decoded == ws.workspaceState())
    let restored = WorkspaceModel(state: decoded)
    #expect(restored.panes == ws.panes)
    #expect(restored.splitVisible == ws.splitVisible)
}

@Test func workspaceStateDecodesWithDefaultsForMissingKeys() throws {
    let minimal = "{\"panes\":[{\"tabs\":[]}]}"
    let decoded = try JSONDecoder().decode(
        WorkspaceState.self, from: Data(minimal.utf8))
    #expect(decoded.panes.count == 1)
    #expect(decoded.sidebarVisible)
    #expect(decoded.inspectorVisible)
    #expect(decoded.focusedPane == 0)
}

@Test func twoPanesMaximum() throws {
    let (state, table, _, _) = try makeState()
    let ws = WorkspaceModel()
    ws.open(.table(table), state: state)
    ws.openInSplit(.table(table), state: state)
    #expect(ws.panes.count <= 2)
}

@Test func restoresFocusedSecondPaneFromLegacySample() throws {
    let (state, table, _, note) = try makeState()
    var saved = WorkspaceState()
    saved.panes = [
        .init(tabs: [.note(note)], activeTab: .note(note)),
        .init(tabs: [.table(table)], activeTab: .table(table)),
    ]
    saved.focusedPane = 1
    saved.splitVisible = false
    let ws = WorkspaceModel(state: saved)
    #expect(ws.splitVisible)
    #expect(ws.activeItem == .table(table))
    ws.open(.note(note), state: state)
    #expect(ws.panes[ws.focusedPane].activeTab == .note(note))
}

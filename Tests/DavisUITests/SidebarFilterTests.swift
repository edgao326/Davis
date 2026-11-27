import DavisCore
import Foundation
import Testing

@testable import DavisUI

private func projectWithTree() throws -> (ProjectState, UUID, UUID, UUID, UUID) {
    var state = ProjectState()
    let data = try state.addFolder(name: "Data")
    let figures = try state.addFolder(name: "Figures")
    let table = try state.addTable(name: "Table1", rows: 5, columns: 2, in: data)
    let calibration = try state.addTable(name: "Calibration", rows: 5, columns: 2, in: data)
    _ = try state.addFigure(name: "Graph1", in: figures)
    return (state, data, figures, table, calibration)
}

@Test func collapsedFolderHidesChildren() throws {
    let (state, data, _, _, _) = try projectWithTree()
    let rows = SidebarTree.rows(state: state, expanded: [], filter: "")
    #expect(rows.contains { $0.node == .folder(data) })
    #expect(!rows.contains { !$0.isFolder })
}

@Test func expandedFolderShowsChildrenInOrder() throws {
    let (state, data, figures, table, calibration) = try projectWithTree()
    let rows = SidebarTree.rows(state: state, expanded: [data, figures], filter: "")
    let nodes = rows.map { $0.node }
    #expect(
        nodes == [
            .folder(data), .table(table), .table(calibration),
            .folder(figures), .figure(state.figures.first!.key),
        ])
    #expect(rows.first { $0.node == .table(table) }?.depth == 1)
}

@Test func filterMatchesCaseInsensitively() throws {
    let (state, data, figures, table, _) = try projectWithTree()
    let rows = SidebarTree.rows(
        state: state, expanded: [data, figures],
        filter: "TAB")
    #expect(rows.contains { $0.node == .table(table) && $0.matching })
    #expect(!rows.contains { $0.node == .table(table) } == false)
}

@Test func filterShowsAncestorsOfMatches() throws {
    let (state, data, figures, table, calibration) = try projectWithTree()
    let rows = SidebarTree.rows(
        state: state, expanded: [data, figures],
        filter: "cal")
    #expect(rows.contains { $0.node == .folder(data) })
    #expect(rows.contains { $0.node == .table(calibration) })
    #expect(!rows.contains { $0.node == .table(table) })
    #expect(!rows.contains { $0.node == .folder(figures) })
}

@Test func filterShowsAllWhenEmpty() throws {
    let (state, data, figures, _, _) = try projectWithTree()
    let rows = SidebarTree.rows(state: state, expanded: [data, figures], filter: "")
    #expect(rows.count == 5)
}

@Test func emptyProjectShowsNoRows() {
    let state = ProjectState()
    #expect(SidebarTree.rows(state: state, expanded: [], filter: "").isEmpty)
}

@Test func projectSidebarGroupsFitOutputsApartFromInputTables() throws {
    var (state, data, plots, table, _) = try projectWithTree()
    let note = try state.addNote(name: "Run notes")
    let y = try #require(state.tables[table]?.columns.last?.id)
    let fit = try state.addDerivation(name: "Linear fit", spec: .fit(
        FitSpec(input: DataRange(table: table, x: nil, y: y), model: .linear)))
    let output = try #require(state.derivations[fit]?.output.table)
    let groups = SidebarTree.groupedRows(state: state, expanded: [data, plots], filter: "")
    #expect(groups.map(\.group) == [.tables, .plots, .fits, .notes])
    #expect(groups[0].rows.contains { $0.node == .table(table) })
    #expect(!groups[0].rows.contains { $0.node == .table(output) })
    #expect(groups[1].rows.contains { if case .figure = $0.node { return true }; return false })
    #expect(groups[2].rows.map(\.node).contains(.table(output)))
    #expect(groups[3].rows.map(\.node) == [.note(note)])
    #expect(SidebarTree.groupedRows(state: state, expanded: [], filter: "cal").map(\.group) == [.tables])
}

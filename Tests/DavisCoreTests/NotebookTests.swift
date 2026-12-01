import DavisCore
import Foundation
import Testing

@Test func notebookOrderAndIdentitySurviveEditsAndUndo() throws {
    let session = ProjectSession()
    try session.perform("Create notebook") { state in
        state.setNotebookTitle("Measurements")
        state.addNotebookProse(title: "Method", text: "Use the same interval.")
        state.addNotebookProse(title: "Interpretation", text: "The response falls.")
    }.get()
    let first = try #require(session.state.notebook?.blocks.first?.id)
    let second = try #require(session.state.notebook?.blocks.last?.id)
    try session.perform("Move block") { try $0.moveNotebookBlock(second, to: 0) }.get()
    #expect(session.state.notebook?.blocks.map(\.id) == [second, first])
    session.undo()
    #expect(session.state.notebook?.blocks.map(\.id) == [first, second])
    session.redo()
    try session.perform("Remove block") { try $0.removeNotebookBlock(first) }.get()
    session.undo()
    #expect(session.state.notebook?.blocks.map(\.id) == [second, first])
    #expect(session.state.notebook?.blocks.last?.content == .prose("Use the same interval."))
}

@Test func notebookDetectsStaleResultsDownstreamOfAFailedAnalysis() throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Measurements", rows: 4, columns: 2)
    try state.setValues(table: table, column: 0, values: [0, 1, 2, 3])
    try state.setValues(table: table, column: 1, values: [3, 4, 6, 7])
    let columns = try #require(state.tables[table]?.columns.map(\.id))
    func linearFit(table: UUID, columns: [UUID]) -> DerivationSpec {
        .fit(FitSpec(input: DataRange(table: table, x: columns[0], y: columns[1]), model: .linear))
    }
    let upstream = try state.addDerivation(name: "Trend", spec: linearFit(table: table, columns: columns))
    DerivationEngine.update(&state)
    let output = try #require(state.derivations[upstream]?.output)
    let upstreamName = try #require(state.derivations[upstream]?.name)
    let outputTable = try #require(output.tableID)
    let downstream = try state.addDerivation(
        name: "Trend of derived values", spec: linearFit(table: outputTable, columns: output.columns))
    DerivationEngine.update(&state)
    let card = try #require(state.results.first { $0.derivation == downstream })
    let source = NotebookBlock.Source.result(card.id)
    #expect(state.notebookStatus(for: source) == .live)
    try state.delete(.table(table))
    DerivationEngine.update(&state)
    #expect(state.analysisState(of: downstream) == .live)
    #expect(state.notebookStatus(for: source) == .stale("Refresh or restore the upstream analysis “\(upstreamName)”."))
}

@Test func liveResultNotebookBlockDoesNotRepublishAndFreezeSurvivesSourceLoss() throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Measurements", rows: 4, columns: 2)
    try state.setValues(table: table, column: 0, values: [0, 1, 2, 3])
    try state.setValues(table: table, column: 1, values: [3, 4, 6, 7])
    let columns = try #require(state.tables[table]?.columns.map(\.id))
    let spec = FitSpec(input: DataRange(table: table, x: columns[0], y: columns[1]), model: .linear)
    let fit = try state.addDerivation(name: "Trend", spec: .fit(spec))
    DerivationEngine.update(&state)
    let initial = try #require(state.results.first)
    let source = NotebookBlock.Source.result(initial.id)
    try state.addNotebookSource(source)
    try state.addNotebookSource(source)
    let block = try #require(state.notebook?.blocks.first)
    let session = ProjectSession(state: state)

    try session.perform("Edit data") { try $0.setValues(table: table, column: 1, values: [5, 7, 9, 12]) }.get()
    #expect(session.state.results.first?.id == initial.id)
    #expect(session.state.results.first?.result.parameters != initial.result.parameters)
    #expect(session.state.notebook?.blocks == [block])
    #expect(session.state.notebookStatus(for: source) == .live)

    try session.perform("Pause") { try $0.setLive(fit, false) }.get()
    #expect(session.state.notebookStatus(for: source) == .paused)
    try session.perform("Edit data again") { try $0.setValues(table: table, column: 1, values: [5, 7, 9, 15]) }.get()
    #expect(!session.state.notebookStatus(for: source).canCapture)
    let snapshot = NotebookBlock.Snapshot.result(summary: "A fixed value", markdown: "A fixed value")
    #expect(throws: EditError.self) {
        try session.perform("Freeze") { try $0.freezeNotebookBlock(block.id, snapshot: snapshot) }.get()
    }
    session.undo()
    try session.perform("Freeze") { try $0.freezeNotebookBlock(block.id, snapshot: snapshot) }.get()
    try session.perform("Delete result") { try $0.deleteResult(id: initial.id) }.get()
    #expect(session.state.notebookStatus(for: source) == .unavailable("The result was removed."))
    #expect(session.state.notebook?.blocks.first?.id == block.id)
    #expect(session.state.notebook?.blocks.first?.content == .frozen(source, snapshot))
    session.undo()
    session.undo()
    #expect(session.state.notebook?.blocks == [block])
}

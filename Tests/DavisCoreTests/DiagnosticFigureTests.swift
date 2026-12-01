import DavisCore
import Foundation
import Testing

@Test func groupedBoxesUseWholeRowsAndFollowSourceEdits() throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Data", rows: 7, columns: 2)
    state.tables[table]?.columns[0].values = .number([8, 7, 4, 9, 2, 10, .infinity])
    state.tables[table]?.columns[1].values = .text(["Treatment", "Masked", "Control", "", "Outside", "Treatment", "Control"])
    try state.mask(table: table, column: 1, rows: 1..<2)
    let columns = try #require(state.tables[table]?.columns)
    let request = DiagnosticFigureRequest.groupedBox(
        table: table, response: columns[0].id, group: columns[1].id,
        scope: .rows(RowSet(ranges: [0..<4, 5..<7])))
    let session = ProjectSession(state: state)
    var figureID: UUID?
    try session.perform("Plot") { figureID = try $0.addDiagnosticFigure(request) }.get()
    let id = try #require(figureID)
    let source = try #require(session.state.figures[id]?.diagnosticSource)
    #expect(session.state.dependents(of: .table(table)).contains(.figure(id)))
    let before = try request.resolve(in: session.state)
    #expect(before.groupLabels == ["Treatment", "Control"])
    #expect(before.x == [1, 2, 1])
    #expect(before.y == [8, 4, 10])
    #expect(before.counts == StudyCounts(total: 7, used: 3, excluded: [.masked: 1, .missing: 2, .outOfScope: 1]))
    try session.perform("Change Group") {
        try $0.setCell(table: table, column: 1, row: 2, text: "New group")
    }.get()
    #expect(try source.request.resolve(in: session.state).groupLabels == ["Treatment", "New group"])
    #expect(session.state.figures[id]?.diagnosticSource == source)
    session.undo()
    #expect(try request.resolve(in: session.state) == before)
    session.undo()
    #expect(session.state.figures[id] == nil)
}

@Test func normalQQUsesMidpointPlottingPositionsAndSortedFiniteData() throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Data", rows: 5, columns: 1)
    let response = try #require(state.tables[table]?.columns.first?.id)
    state.tables[table]?.columns[0].values = .number([8, -1, 70, .nan, 8])
    try state.mask(table: table, column: 0, rows: 2..<3)
    let data = try DiagnosticFigureRequest.normalQQ(table: table, response: response, scope: .all).resolve(in: state)
    #expect(data.y == [-1, 8, 8])
    #expect(data.x.count == 3)
    // Standard normal inverse CDF at (i - 0.5) / 3.
    let expected = [-0.967421566101701, 0, 0.967421566101701]
    #expect(zip(data.x, expected).allSatisfy { abs($0 - $1) < 1e-12 })
}

@Test func residualPlotUsesFitInputInsteadOfUniformCurveAndTracksRefits() throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Data", rows: 6, columns: 2)
    state.tables[table]?.columns[0].values = .number([0, 1, 9, 2, 3, 11])
    state.tables[table]?.columns[1].values = .number([1, 4, 200, 4, 7, 100])
    try state.mask(table: table, column: 1, rows: 2..<3)
    let columns = try #require(state.tables[table]?.columns)
    var fit = FitSpec(input: DataRange(table: table, x: columns[0].id, y: columns[1].id, rows: 0..<5), model: .linear)
    fit.curve = .uniform(points: 80)
    let id = try state.addDerivation(name: "Fit", spec: .fit(fit))
    DerivationEngine.update(&state)
    let request = DiagnosticFigureRequest.residuals(fit: id)
    let data = try request.resolve(in: state)
    #expect(data.x == [0, 1, 2, 3])
    // OLS intercept 1.3 and slope 1.8 for the four included pairs.
    let expected = [-0.3, 0.9, -0.9, 0.3]
    #expect(zip(data.y, expected).allSatisfy { abs($0 - $1) < 1e-6 })
    let samples = try #require(state.derivations[id]?.result?.fitDiagnostics?.samples)
    #expect(!fit.residuals)
    #expect(samples.sourceRows == [0, 1, 3, 4])
    #expect(samples.observed == [1, 4, 4, 7])
    #expect(samples.weights == [1, 1, 1, 1])
    #expect(samples.x == data.x)
    #expect(samples.residuals == data.y)
    #expect(samples.fitted.count == 4)
    var savedState = state
    savedState.derivations[id]?.result?.parameters = []
    #expect(try request.resolve(in: savedState) == data)
    savedState = state
    savedState.derivations[id]?.result?.fitDiagnostics = nil
    #expect(try request.resolve(in: savedState) == data)
    let session = ProjectSession(state: state)
    try session.perform("Mask X") { try $0.mask(table: table, column: 0, rows: 1..<2) }.get()
    #expect(try request.resolve(in: session.state).x == [0, 2, 3])
    try session.perform("Freeze Fit") { try $0.freeze(id) }.get()
    try session.perform("Edit Response") { try $0.setCell(table: table, column: 1, row: 0, text: "100") }.get()
    #expect(throws: EditError.self) { try request.resolve(in: session.state) }
}

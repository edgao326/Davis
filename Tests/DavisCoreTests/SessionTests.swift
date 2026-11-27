import DavisNumerics
import DavisTestSupport
import Foundation
import Testing

@testable import DavisCore

private func numericSession(_ rows: [[Double]]) -> (ProjectSession, UUID, [UUID]) {
    var p = ProjectState()
    guard
        let t = try? p.addTable(
            name: "Data", rows: rows.count,
            columns: rows[0].count)
    else { fatalError() }
    for c in rows[0].indices {
        try? p.setColumnName(table: t, column: c, name: "\(c + 1)")
    }
    for r in rows.indices {
        for c in rows[0].indices {
            try? p.setCell(table: t, column: c, row: r, text: String(rows[r][c]))
        }
    }
    return (ProjectSession(state: p), t, p.tables[t]?.columns.map { $0.id } ?? [])
}

private func numbers(_ state: ProjectState, _ table: UUID, _ column: Int) -> [Double] {
    guard case .number(let a) = state.tables[table]?.columns[column].values else { return [] }
    return a
}

private func failedMessage(_ state: ProjectState, _ id: UUID) -> String? {
    if case .failed(let message) = state.derivations[id]?.status { return message }
    return nil
}

@Test func formulaColumnFollowsEditsAndUndoRestoresBoth() throws {
    let (session, t, _) = numericSession([[1, 0], [2, 0], [3, 0]])
    var z: UUID?
    session.perform("add column") { s in z = try? s.addColumn(table: t, name: "z") }
    let zID = try #require(z)
    session.perform("add formula") { s in
        _ = try? s.addDerivation(
            name: "z formula",
            spec: .columnFormula(
                .init(table: t, column: zID, expression: "col(\"1\")*2")))
    }
    #expect(numbers(session.state, t, 2) == [2, 4, 6])
    session.perform("edit") { try? $0.setCell(table: t, column: 0, row: 0, text: "5") }
    #expect(numbers(session.state, t, 2)[0] == 10)
    session.undo()
    #expect(numbers(session.state, t, 0)[0] == 1)
    #expect(numbers(session.state, t, 2)[0] == 2)
    session.redo()
    #expect(numbers(session.state, t, 0)[0] == 5)
    #expect(numbers(session.state, t, 2)[0] == 10)
}

@Test func formulaChainUpdatesProducersBeforeConsumers() {
    let (session, t, _) = numericSession([[1, 0, 0], [2, 0, 0], [3, 0, 0]])
    var ids: [UUID] = []
    session.perform("columns") { s in
        ids.append((try? s.addColumn(table: t, name: "b")) ?? UUID())
        ids.append((try? s.addColumn(table: t, name: "a")) ?? UUID())
    }
    // a = b + 1 depends on b = col("1") * 2; added in reverse order.
    session.perform("formulas") { s in
        _ = try? s.addDerivation(
            name: "a",
            spec: .columnFormula(
                .init(table: t, column: ids[1], expression: "col(\"b\")+1")))
        _ = try? s.addDerivation(
            name: "b",
            spec: .columnFormula(
                .init(table: t, column: ids[0], expression: "col(\"1\")*2")))
    }
    #expect(numbers(session.state, t, 3) == [2, 4, 6])
    #expect(numbers(session.state, t, 4) == [3, 5, 7])
}

@Test func formulaCycleFailsOnlyItsMembers() {
    let (session, t, columns) = numericSession([[0, 0, 1], [0, 0, 1]])
    var aID: UUID?
    var bID: UUID?
    var okID: UUID?
    session.perform("formulas") { s in
        aID = try? s.addDerivation(
            name: "A",
            spec: .columnFormula(
                .init(table: t, column: columns[0], expression: "col(\"2\")+1")))
        bID = try? s.addDerivation(
            name: "B",
            spec: .columnFormula(
                .init(table: t, column: columns[1], expression: "col(\"1\")+1")))
        okID = try? s.addDerivation(
            name: "ok",
            spec: .columnFormula(
                .init(table: t, column: columns[2], expression: "i*2")))
    }
    for id in [aID, bID].compactMap({ $0 }) {
        #expect(failedMessage(session.state, id) == "These formulas refer to each other.")
    }
    if let okID {
        #expect(failedMessage(session.state, okID) == nil)
        #expect(numbers(session.state, t, 2) == [2, 4])
    }
}

@Test func fitDerivationFollowsDataAndUndoRestoresNumbers() throws {
    let data = ReferenceData.D_gauss()
    let (session, t, c) = numericSession(zip(data.x, data.y).map { [$0, $1] })
    var id: UUID?
    session.perform("fit") { s in
        id = try? s.addDerivation(
            name: "fit",
            spec: .fit(
                FitSpec(
                    input: .init(table: t, x: c[0], y: c[1]), model: .gauss)))
    }
    let fitID = try #require(id)
    guard let d = session.state.derivations[fitID],
        case .ok = d.status
    else {
        Issue.record("fit failed: \(String(describing: session.state.derivations.values.first?.status))")
        return
    }
    let expected = Goldens.doubles("fit_gauss.parameters")
    for i in 0..<4 {
        Goldens.expectClose(d.result?.parameters[i].value ?? .nan, expected[i], rel: 1e-5)
    }
    let before = d.result?.parameters[2].value
    session.perform("edit") {
        try? $0.setCell(table: t, column: 1, row: 0, text: "9.9")
    }
    #expect(session.state.derivations[fitID]?.result?.parameters[2].value != before)
    session.undo()
    #expect(session.state.derivations[fitID]?.result?.parameters[2].value == before)
}

@Test func missingInputColumnFailsAndKeepsOldOutput() throws {
    let (session, t, c) = numericSession([[1, 2], [2, 4], [3, 6]])
    var id: UUID?
    session.perform("stats") { s in
        id = try? s.addDerivation(
            name: "stats",
            spec: .statistics(
                .init(table: t, columns: [c[1]])))
    }
    let statsID = try #require(id)
    guard let d = session.state.derivations[statsID],
        case .ok = d.status
    else {
        Issue.record()
        return
    }
    let outTable = d.output.table
    let oldValues = session.state.tables[outTable]?.columns[1].values
    session.perform("delete column") {
        try? $0.removeColumns(table: t, columns: [1])
    }
    guard let message = failedMessage(session.state, statsID) else {
        Issue.record("expected failure")
        return
    }
    #expect(message == "Column '2' no longer exists.")
    #expect(session.state.tables[outTable]?.columns[1].values == oldValues)
}

@Test func coalescingMergesEditsWithinOneSecond() {
    let (session, t, _) = numericSession([[1], [2]])
    var base = Date(timeIntervalSince1970: 1_000_000)
    session.now = { base }
    for i in 0..<100 {
        session.perform("type", coalesce: "cell") {
            try? $0.setCell(table: t, column: 0, row: 0, text: "\(i)")
        }
        base = base.addingTimeInterval(0.5)
    }
    #expect(numbers(session.state, t, 0)[0] == 99)
    session.undo()
    #expect(numbers(session.state, t, 0)[0] == 1)
    #expect(session.canUndo == false)
    // A gap over one second starts a new step.
    session.perform("a", coalesce: "k") { try? $0.setCell(table: t, column: 0, row: 0, text: "7") }
    base = base.addingTimeInterval(2)
    session.perform("b", coalesce: "k") { try? $0.setCell(table: t, column: 0, row: 0, text: "8") }
    session.undo()
    #expect(numbers(session.state, t, 0)[0] == 7)
}

@Test func undoLimitDropsOldest() {
    let (session, t, _) = numericSession([[1], [2]])
    session.undoLimit = 3
    for i in 0..<5 {
        session.perform("e\(i)") {
            try? $0.setCell(table: t, column: 0, row: 0, text: "\(i + 10)")
        }
    }
    var undos = 0
    while session.canUndo {
        session.undo()
        undos += 1
    }
    #expect(undos == 3)
    #expect(numbers(session.state, t, 0)[0] == 11)
}

@Test func undoSnapshotsShareUntouchedColumns() throws {
    var p = ProjectState()
    let t = try p.addTable(name: "Big", rows: 100_000, columns: 20)
    let session = ProjectSession(state: p)
    session.perform("fill") { s in
        for c in 0..<20 {
            s.tables[t]?.columns[c].values = .number([Double](repeating: 1, count: 100_000))
            s.tables[t]?.columns[c].revision += 1
        }
    }
    for i in 0..<50 {
        session.perform("edit", coalesce: "cell\(i)") {
            try? $0.setCell(table: t, column: 0, row: i, text: "2")
        }
    }
    // The 19 untouched columns share storage between the earliest and the
    // newest state: same base address of their value arrays.
    session.undo()
    let old = session.state
    session.redo()
    let new = session.state
    func base(_ state: ProjectState, _ column: Int) -> UnsafePointer<Double>? {
        guard case .number(let a) = state.tables[t]?.columns[column].values else { return nil }
        return a.withUnsafeBufferPointer { $0.baseAddress }
    }
    for c in 1..<20 {
        #expect(base(old, c) == base(new, c))
    }
}

@Test func resultCardsAreAddedReplacedAndRemoved() throws {
    let data = ReferenceData.D_gauss()
    let (session, t, c) = numericSession(zip(data.x, data.y).map { [$0, $1] })
    var id: UUID?
    session.perform("fit") { s in
        id = try? s.addDerivation(
            name: "f",
            spec: .fit(
                FitSpec(
                    input: .init(table: t, x: c[0], y: c[1]), model: .gauss)))
    }
    let fitID = try #require(id)
    #expect(session.state.results.count == 1)
    #expect(session.state.results[0].title == "Gaussian fit of 2")
    #expect(session.state.results[0].result.parameters.count == 4)
    #expect(session.state.results[0].result.statistics["chi2PerDof"] != nil)
    // Editing data replaces the card, keeping one card for the derivation.
    session.perform("edit") { try? $0.setCell(table: t, column: 1, row: 0, text: "8.8") }
    #expect(session.state.results.count == 1)
    // Removing the derivation removes its card.
    session.perform("remove") {
        try? $0.removeDerivation(fitID, keepOutputs: true)
    }
    #expect(session.state.results.isEmpty)
    #expect(session.state.derivations[fitID] == nil)
}

@Test func failedEditChangesNothing() {
    let (session, t, _) = numericSession([[1], [2]])
    let result = session.perform("bad") {
        try $0.setCell(table: t, column: 9, row: 0, text: "x")
    }
    if case .failure = result {} else { Issue.record() }
    #expect(numbers(session.state, t, 0) == [1, 2])
    #expect(session.canUndo == false)
}

@Test func freezeStopsUpdating() throws {
    let (session, t, columns) = numericSession([[1, 0], [2, 0]])
    var id: UUID?
    session.perform("f") { s in
        id = try? s.addDerivation(
            name: "d",
            spec: .columnFormula(
                .init(table: t, column: columns[1], expression: "col(\"1\")*2")))
    }
    let dID = try #require(id)
    session.perform("freeze") { try? $0.freeze(dID) }
    session.perform("edit") { try? $0.setCell(table: t, column: 0, row: 0, text: "9") }
    #expect(numbers(session.state, t, 1) == [2, 4])
    #expect(session.state.derivations[dID]?.live == false)
}

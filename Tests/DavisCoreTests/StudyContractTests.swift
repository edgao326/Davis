import DavisCore
import Foundation
import Testing

private struct FixtureStudyRunner: StudyRunner {
    static let method: StudyMethodID = "test.contracts.group-means"

    var methods: [StudyMethodDescriptor] {
        [
            StudyMethodDescriptor(
                id: Self.method, question: .summarizeByGroup, title: "Group Means",
                roles: [
                    .init(role: .response, label: "Response", kind: .numeric),
                    .init(role: .group, label: "Group", kind: .categorical),
                    .init(role: .x, label: "X", kind: .numeric, optional: true),
                ],
                settings: [.init(key: "check", label: "Check", default: .choice("ok"))])
        ]
    }

    func run(_ data: StudyData, method: StudyMethodID, settings: [String: StudySetting]) throws -> StudyResult {
        if settings["check"] == .choice("throw") { throw EditError("Fixture error.") }
        let groups = data.groupOrder.map { label in
            let values = zip(data.categorical[.group] ?? [], data.numeric[.response] ?? [])
                .filter { $0.0 == label }.map { $0.1 }
            return StudyGroupSummary(label: label, n: values.count, mean: values.reduce(0, +) / Double(values.count))
        }
        var warnings = [StudyWarning(code: "fixture.advice", message: "Fixture advice.")]
        if settings["check"] == .choice("block") {
            warnings.append(StudyWarning(code: "fixture.block", message: "Fixture block.", blocking: true))
        }
        return StudyResult(
            groups: groups, diagnostics: [
                StudyDiagnostic(kind: "raw", series: [
                    "rows": data.rows.map(Double.init), "response": data.numeric[.response] ?? [],
                ])
            ], warnings: warnings, counts: data.counts)
    }
}

private struct StudyFixture {
    var state = ProjectState()
    let table: UUID
    let columns: [UUID]
    var spec: StudySpec

    init(response: [Double] = [2, 4, 8], group: ColumnValues = .text(["B", "B", "A"])) throws {
        StudyRunnerRegistry.shared.register(FixtureStudyRunner())
        table = try state.addTable(name: "Input", rows: response.count, columns: 3)
        columns = try #require(state.tables[table]?.columns.map(\.id))
        state.tables[table]?.columns[0].name = "Measurement"
        state.tables[table]?.columns[0].values = .number(response)
        state.tables[table]?.columns[1].values = group
        state.tables[table]?.columns[2].values = .number(response.indices.map { Double(($0 + 1) * 10) })
        spec = StudySpec(
            question: .summarizeByGroup, method: FixtureStudyRunner.method,
            input: StudyInput(table: table, roles: [.response: columns[0], .group: columns[1]]))
    }

    func add(to session: ProjectSession) throws -> UUID {
        var id: UUID?
        try session.perform("Add Study") { id = try $0.addDerivation(name: "Study", spec: .study(spec)) }.get()
        return try #require(id)
    }
}

@Test func studyRowPolicyDropsWholeRowsAndPreservesGroupOrder() throws {
    var f = try StudyFixture(
        response: [1, 2, 3, .infinity, 5, 6, 7, 8, .nan, 10],
        group: .text(["A", "B", "masked", "B", "", "A", "unused", "B", "B", "A"]))
    try f.state.mask(table: f.table, column: 1, rows: 2..<3)
    f.spec.input.roles[.x] = f.columns[2]
    f.spec.input.scope = RowScope(
        rows: 1..<10, selection: RowSet(ranges: [1..<6, 7..<10]), xMin: 20, xMax: 90)
    let preview = f.state.previewStudy(f.spec)
    let result = try #require(preview.result)
    #expect(preview.preflight.counts == StudyCounts(
        total: 10, used: 3, excluded: [.outOfScope: 3, .masked: 1, .missing: 3]))
    #expect(preview.preflight.counts == result.counts)
    #expect(result.diagnostics.first?.series["rows"] == [1, 5, 7])
    #expect(result.diagnostics.first?.series["response"] == [2, 6, 8])
    #expect(result.groups == [.init(label: "B", n: 2, mean: 5), .init(label: "A", n: 1, mean: 6)])
    #expect(preview.preflight.warnings == result.warnings)
}

@Test func studyRowScopeUsesExplicitSelectionAndFallsBackToRowNumberWithoutX() throws {
    var f = try StudyFixture(group: .number([42, 99, 42]))
    f.spec.input.scope = .rows(RowSet(ranges: [0..<1, 2..<3]))
    f.spec.input.scope.xMin = 1
    f.spec.input.scope.xMax = 3
    let result = try #require(f.state.previewStudy(f.spec).result)
    #expect(result.diagnostics.first?.series["rows"] == [0, 2])
    #expect(result.groups == [.init(label: "42.0", n: 2, mean: 5)])
    f.spec.input.scope.xMin = 3
    #expect(f.state.previewStudy(f.spec).result?.diagnostics.first?.series["rows"] == [2])
}

@Test func studyPreviewDoesNotPublishOrChangeUndoAndReportsStudyIssues() throws {
    var f = try StudyFixture()
    let session = ProjectSession(state: f.state)
    var changes = 0
    session.onChange = { _ in changes += 1 }
    #expect(session.state.previewStudy(f.spec).result != nil)
    #expect(session.state == f.state)
    #expect(session.revision == 0)
    #expect(!session.canUndo)
    #expect(changes == 0)

    f.spec.input.scope = .rows(RowSet())
    let empty = session.state.previewStudy(f.spec)
    #expect(empty.result == nil)
    #expect(empty.preflight.counts == .init(total: 3, used: 0, excluded: [.outOfScope: 3]))
    #expect(empty.preflight.issues.first?.message == "No usable rows remain.")

    f.spec.input.scope = .all
    f.spec.input.roles[.response] = f.columns[1]
    let invalid = session.state.previewStudy(f.spec)
    #expect(invalid.result == nil)
    #expect(invalid.preflight.issues.first?.message.contains("is not numeric.") == true)
    #expect(invalid.preflight.issues.first?.remedy == "Select a numeric column for Response.")

    f.spec.input.roles[.response] = nil
    #expect(session.state.previewStudy(f.spec).preflight.issues.first?.message == "Response is required.")
    f.spec.input.roles[.response] = f.columns[0]
    f.spec.settings["check"] = .choice("throw")
    let error = session.state.previewStudy(f.spec)
    #expect(error.error == "Fixture error.")
    #expect(error.result == nil)
    f.spec.settings["check"] = .choice("block")
    let blocked = session.state.previewStudy(f.spec)
    #expect(blocked.result == nil)
    #expect(blocked.preflight.warnings.contains { $0.blocking })
    #expect(blocked.preflight.issues.first?.message == "Fixture block.")
    f.spec.method = "test.contracts.unavailable"
    #expect(session.state.previewStudy(f.spec).preflight.issues.first?.message == "This analysis method is unavailable.")
}

@Test func studyLiveEditsKeepOneResultAndUpdateProvenance() throws {
    let f = try StudyFixture()
    let session = ProjectSession(state: f.state)
    let id = try f.add(to: session)
    let d = try #require(session.state.derivations[id])
    let card = try #require(session.state.results.first)
    let inputRevision = try #require(session.state.tables[f.table]?.columns[0].revision)
    #expect(session.state.analysisState(of: id) == .live)
    #expect(d.runRevision == 1)
    #expect(d.output.tableID == nil)
    #expect(session.state.tables == f.state.tables)
    #expect(d.result?.title == "Group Means of Measurement, B")
    #expect(d.result?.study?.groups.first?.mean == 3)
    #expect(d.result?.provenance?.inputs[f.columns[0]] == .init(name: "Measurement", revision: inputRevision))
    #expect(d.provenance == d.result?.provenance)
    var effective = f.spec
    effective.settings["check"] = .choice("ok")
    #expect(d.provenance?.settings == .study(effective))

    try session.perform("Mask") { try $0.mask(table: f.table, column: 0, rows: 0..<1) }.get()
    let masked = try #require(session.state.derivations[id])
    #expect(masked.result?.study?.groups.first?.mean == 4)
    #expect(masked.runRevision == d.runRevision + 1)
    #expect(masked.provenance?.inputs[f.columns[0]]?.revision == inputRevision + 1)
    #expect(session.state.results.map(\.id) == [card.id])

    try session.perform("Edit") { try $0.setCell(table: f.table, column: 0, row: 1, text: "9") }.get()
    let edited = try #require(session.state.derivations[id])
    #expect(edited.result?.study?.groups.first?.mean == 9)
    #expect(edited.runRevision == masked.runRevision + 1)
    #expect(session.state.results.map(\.id) == [card.id])
    #expect(session.state.results.first?.result == edited.result)

    try session.perform("Remove") { try $0.removeDerivation(id, keepOutputs: false) }.get()
    #expect(session.state.tables.keys == f.state.tables.keys)
    #expect(session.state.derivations.isEmpty)
    #expect(session.state.results.isEmpty)
}

@Test func studyPauseResumeAndFreeze() throws {
    let f = try StudyFixture()
    let session = ProjectSession(state: f.state)
    let id = try f.add(to: session)
    let before = try #require(session.state.derivations[id])
    try session.perform("Pause") { try $0.setLive(id, false) }.get()
    #expect(session.state.analysisState(of: id) == .paused)
    try session.perform("Edit") { try $0.setCell(table: f.table, column: 0, row: 0, text: "8") }.get()
    #expect(session.state.analysisState(of: id) == .stale)
    #expect(session.state.derivations[id]?.result == before.result)
    #expect(session.state.derivations[id]?.runRevision == before.runRevision)
    try session.perform("Resume") { try $0.setLive(id, true) }.get()
    #expect(session.state.analysisState(of: id) == .live)
    let resumed = try #require(session.state.derivations[id])
    #expect(resumed.result?.study?.groups.first?.mean == 6)
    #expect(resumed.runRevision == before.runRevision + 1)

    try session.perform("Freeze") { try $0.freeze(id) }.get()
    try session.perform("Edit") { try $0.setCell(table: f.table, column: 0, row: 0, text: "100") }.get()
    #expect(session.state.analysisState(of: id) == .frozen)
    #expect(session.state.derivations[id]?.result == resumed.result)
    #expect(session.state.derivations[id]?.provenance == resumed.provenance)
    #expect(throws: EditError.self) { try session.perform("Resume") { try $0.setLive(id, true) }.get() }
    #expect(session.state.analysisState(of: id) == .frozen)
}

@Test func studyDeleteInputRetainsPreviousValuesAndUndoRestoresLiveResult() throws {
    let f = try StudyFixture()
    let session = ProjectSession(state: f.state)
    let id = try f.add(to: session)
    let before = session.state
    try session.perform("Delete Input") { try $0.removeColumns(table: f.table, columns: [0]) }.get()
    #expect(session.state.analysisState(of: id) == .failed(
        message: "Column 'Measurement' no longer exists.", hasPreviousValues: true))
    #expect(session.state.derivations[id]?.runRevision == 1)
    #expect(session.state.derivations[id]?.result == before.derivations[id]?.result)
    #expect(session.state.results == before.results)
    session.undo()
    #expect(session.state == before)
    #expect(session.state.analysisState(of: id) == .live)
    session.undo()
    #expect(session.state == f.state)
    session.redo()
    #expect(session.state == before)
}

@Test func fitAndOutputOnlyDerivationsRecordSuccessfulRunProvenance() throws {
    let f = try StudyFixture()
    let session = ProjectSession(state: f.state)
    var fit: UUID?
    var derivative: UUID?
    let range = DataRange(table: f.table, x: f.columns[2], y: f.columns[0], rows: 0..<3, xMin: 10)
    try session.perform("Analyze") {
        fit = try $0.addDerivation(name: "Fit", spec: .fit(.init(input: range, model: .linear)))
        derivative = try $0.addDerivation(name: "Derivative", spec: .differentiate(.init(input: range)))
    }.get()
    let fitID = try #require(fit)
    let derivativeID = try #require(derivative)
    let p = try #require(session.state.derivations[fitID]?.result?.provenance)
    #expect(p.derivation == fitID)
    #expect(p.method == "Linear fit")
    #expect(p.rowScope == RowScope(rows: 0..<3, xMin: 10))
    #expect(p.runRevision == 1)
    #expect(Set(p.inputs.keys) == [f.columns[2], f.columns[0]])
    #expect(session.state.derivations[derivativeID]?.provenance?.method == "differentiate")
    #expect(session.state.derivations[derivativeID]?.result == nil)
}

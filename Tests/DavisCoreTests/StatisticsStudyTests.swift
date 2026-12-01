import DavisCore
import Foundation
import Testing

@Test func realPairedStudyUsesOriginalRowsAndUpdatesTheSameResult() throws {
    var fixture = try StatisticsStudyFixture(
        .pairedT, [.number([11, 70, 14, 17, .infinity, 16, 22]), .number([10, 5, 11, 15, 14, 15, 17])])
    fixture.state.tables[fixture.table]?.columns[0].unit = "°C"
    fixture.state.tables[fixture.table]?.columns[1].unit = "°C"
    try fixture.state.mask(table: fixture.table, column: 1, rows: 1..<2)
    let preview = fixture.state.previewStudy(fixture.spec)
    let result = try #require(preview.result)
    let estimate = try #require(result.estimate)
    #expect(result.counts == .init(total: 7, used: 5, excluded: [.masked: 1, .missing: 1]))
    #expect(estimate.unit == "°C")
    #expect(abs(estimate.value - 2.4) < 1e-12)
    #expect(abs((try #require(result.tests.first?.pValue)) - 0.03267792333680302) < 1e-11)
    #expect(result.groups.first?.n == 5)

    let session = ProjectSession(state: fixture.state)
    var committedID: UUID?
    try session.perform("Paired t-test") {
        committedID = try $0.addDerivation(name: "Paired t-test", spec: .study(fixture.spec))
    }.get()
    let id = try #require(committedID)
    try session.perform("Mask pair") { try $0.mask(table: fixture.table, column: 0, rows: 6..<7) }.get()
    #expect(session.state.derivations.count == 1)
    #expect(session.state.derivations[id]?.result?.study?.counts.excluded[.masked] == 2)
    #expect(session.state.derivations[id]?.result?.study?.estimate?.value == 1.75)
}

@Test func realGroupedStudiesShareExclusionsAndWelchRequiresExplicitOrder() throws {
    var fixture = try StatisticsStudyFixture(.groupedSummary, [
        .number([4, 7, 101, 5, 11, 12, 9]), .text(["B", "A", "", "B", "A", "masked", "B"]),
    ])
    try fixture.state.mask(table: fixture.table, column: 0, rows: 5..<6)
    let summary = try #require(fixture.state.previewStudy(fixture.spec).result)
    #expect(summary.counts == .init(total: 7, used: 5, excluded: [.missing: 1, .masked: 1]))
    #expect(summary.groups.map(\.label) == ["B", "A"])
    #expect(summary.groups.map(\.n) == [3, 2])
    fixture.use(.oneWayANOVA)
    let anova = try #require(fixture.state.previewStudy(fixture.spec).result)
    #expect(anova.tests.map(\.name) == ["Omnibus F"])
    #expect(anova.effectSizes.map(\.id) == ["etaSquared"])

    fixture.use(.welchT)
    let missingContrast = fixture.state.previewStudy(fixture.spec)
    #expect(missingContrast.result == nil)
    #expect(missingContrast.error?.contains("distinct observed groups") == true)
    fixture.spec.settings = [
        StatisticsStudyMethod.firstGroup: .choice("A"), StatisticsStudyMethod.secondGroup: .choice("B"),
    ]
    let welch = try #require(fixture.state.previewStudy(fixture.spec).result)
    #expect(welch.estimate?.label == "Mean difference (A − B)")
    #expect(welch.estimate?.value == 3)
    #expect(welch.groups.map(\.n) == [2, 3])
}

@Test func realCategoricalStudyDropsMissingCategoriesAndRetainsSparseWarning() throws {
    var fixture = try StatisticsStudyFixture(.chiSquare, [
        .text(["", "A", "B", "B", "B"]), .text(["unused", "X", "Y", "Y", "Y"]),
    ])
    let preview = fixture.state.previewStudy(fixture.spec)
    let result = try #require(preview.result)
    #expect(result.counts.excluded[.missing] == 1)
    #expect(result.warnings.map(\.code) == ["sparseExpectedCounts"])
    #expect(result.warnings.first?.blocking == false)
    #expect(result.warnings == preview.preflight.warnings)
    let cells = try #require(result.diagnostics.first)
    #expect(cells.rowLabels == ["A", "B"])
    #expect(cells.columnLabels == ["X", "Y"])
    #expect(cells.series["observed"] == [1, 0, 0, 3])
    #expect(cells.series["expected"] == [0.25, 0.75, 0.75, 2.25])
    #expect(try JSONDecoder().decode(StudyResult.self, from: JSONEncoder().encode(result)) == result)

    try fixture.state.mask(table: fixture.table, column: 0, rows: 1..<2)
    let invalid = fixture.state.previewStudy(fixture.spec)
    #expect(invalid.result == nil)
    #expect(invalid.error?.contains("two observed categories") == true)
}

@Test func realOneSampleStudyBlocksZeroVarianceAndInsufficientScope() throws {
    var fixture = try StatisticsStudyFixture(.oneSampleT, [.number([2, 2, 2])])
    let constant = fixture.state.previewStudy(fixture.spec)
    #expect(constant.result == nil)
    #expect(constant.error?.contains("All measurements are the same") == true)
    fixture.spec.input.scope.rows = 0..<1
    let insufficient = fixture.state.previewStudy(fixture.spec)
    #expect(insufficient.result == nil)
    #expect(insufficient.preflight.counts == .init(total: 3, used: 1, excluded: [.outOfScope: 2]))
    #expect(insufficient.error?.contains("at least two measurements") == true)
}

private struct StatisticsStudyFixture {
    var state = ProjectState()
    let table: UUID
    let columns: [UUID]
    var spec: StudySpec

    init(_ method: StatisticsStudyMethod, _ values: [ColumnValues]) throws {
        let count = try #require(values.first?.count)
        table = try state.addTable(name: "Input", rows: count, columns: values.count)
        columns = try #require(state.tables[table]?.columns.map(\.id))
        for (index, column) in values.enumerated() { state.tables[table]?.columns[index].values = column }
        spec = .init(question: method.descriptor.question, method: method.id, input: .init(table: table, roles: [:]))
        use(method)
    }

    mutating func use(_ method: StatisticsStudyMethod) {
        let mapping = zip(method.descriptor.roles.map(\.role), columns)
        spec = .init(question: method.descriptor.question, method: method.id,
                     input: .init(table: table, roles: Dictionary(uniqueKeysWithValues: mapping)))
    }
}

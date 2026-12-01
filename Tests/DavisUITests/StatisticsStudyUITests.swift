import DavisCore
import Testing

@testable import DavisUI

@MainActor
@Test func statisticsQuestionOpensPinnedDraftAndRunsRealPairedMethod() throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Before and After", rows: 5, columns: 2)
    try state.setValues(table: table, column: 0, values: [11, 14, 17, 16, 22])
    try state.setValues(table: table, column: 1, values: [10, 11, 15, 15, 17])
    let ids = try #require(state.tables[table]?.columns.map(\.id))
    let project = ProjectModel(state: state)
    let workspace = WorkspaceModel()
    let context = CommandContext(project: project, workspace: workspace, window: nil)
    let registry = CommandRegistry.standard
    let menuID = "study.compareTwoGroups"
    let task = try #require(FunctionBarTask.tasks(in: registry).first { $0.commandID == menuID })
    #expect(task.group == .analyze)
    #expect(task.availability(in: registry, context: context)?.isEnabled == false)
    workspace.open(.table(table), state: state)
    workspace.tableSelection = .rows([0, 2, 3, 4], active: 0)
    #expect(registry.menuItems("Statistics").contains { $0.id == menuID })
    #expect(task.run(in: registry, context: context))
    let draft = try #require(workspace.analysisDraft)
    guard case .study(var spec) = draft.spec else {
        Issue.record("Expected a study draft.")
        return
    }
    #expect(spec.input.table == table)
    #expect(spec.input.scope.selection == RowSet(ranges: [0..<1, 2..<5]))
    #expect(project.state.derivations.isEmpty)
    #expect(StudyRunnerRegistry.shared.methods(for: .compareTwoGroups).map(\.id) ==
            [StatisticsStudyMethod.welchT.id, StatisticsStudyMethod.pairedT.id])
    spec.method = StatisticsStudyMethod.pairedT.id
    spec.input.roles = [.first: ids[0]]
    draft.spec = .study(spec)
    #expect(draft.computePreview(in: project.state).errorMessage?.contains("Second measurement is required") == true)
    spec.input.roles[.second] = ids[1]
    draft.spec = .study(spec)
    let preview = draft.computePreview(in: project.state)
    #expect(preview.result?.study?.estimate?.value == 2.25)
    #expect(preview.studyPreflight?.counts.excluded[.outOfScope] == 1)
    #expect(CommandDefinitions.featureAnalysisForms.filter { $0.matches(draft.spec) }.count == 1)
    #expect(project.state.derivations.isEmpty)
    let id = try #require(draft.commit(into: project, workspace: workspace))
    #expect(project.state.derivations[id]?.result?.study?.estimate?.value == 2.25)
    #expect(project.state.tables.count == 1)
}

@Test func exportedStudyIncludesCountsAndSparseWarning() {
    let study = StudyResult(
        tests: [.init(name: "Pearson χ²", statistic: 40, df: 1, pValue: 0)],
        diagnostics: [.init(kind: "contingency", series: ["observed": [2], "expected": [1.5]], rowLabels: ["A"], columnLabels: ["B"])],
        warnings: [.init(code: "sparseExpectedCounts", message: "Expected counts are sparse.")],
        counts: .init(total: 3, used: 2, excluded: [.masked: 1]))
    let card = ResultCard(title: "Study", result: AnalysisResult(title: "Study", study: study))
    for formatted in [ResultFormatter.plainText(card), ResultFormatter.markdown(card), ResultFormatter.latex(card)] {
        #expect(formatted.contains("Expected counts are sparse."))
        #expect(formatted.contains("2 of 3 rows used"))
        #expect(formatted.contains("A / B: 2 (1.5)"))
        #expect(formatted.contains("p < 1e−15"))
    }
}

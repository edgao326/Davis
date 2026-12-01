import DavisCore
import Testing

@testable import DavisUI

private struct PresentationStudyRunner: StudyRunner {
    static let method: StudyMethodID = "test.presentation.summary"
    let methods: [StudyMethodDescriptor] = [
        .init(id: Self.method, question: .summarize, title: "Test Summary",
              roles: [.init(role: .response, label: "Response", kind: .numeric)])
    ]

    func run(_ data: StudyData, method: StudyMethodID, settings: [String: StudySetting]) throws -> StudyResult {
        StudyResult(counts: data.counts)
    }
}

@MainActor
@Test func studyFormRegistersAndOpensResultWithoutCreatingOutputTable() throws {
    StudyRunnerRegistry.shared.register(PresentationStudyRunner())
    var state = ProjectState()
    let table = try state.addTable(name: "Input", rows: 3, columns: 1)
    try state.setValues(table: table, column: 0, values: [1, 2, 3])
    let column = try #require(state.tables[table]?.columns.first?.id)
    let spec = DerivationSpec.study(.init(
        question: .summarize, method: PresentationStudyRunner.method,
        input: .init(table: table, roles: [.response: column], scope: .rows(.init(ranges: [0..<1, 2..<3])))))
    let forms = CommandDefinitions.featureAnalysisForms
    #expect(forms.filter { $0.matches(spec) }.count == 1)
    #expect(forms.allSatisfy { !$0.matches(.statistics(.init(table: table, columns: [column]))) })

    let project = ProjectModel(state: state)
    let workspace = WorkspaceModel()
    workspace.open(.table(table), state: state)
    let context = CommandContext(project: project, workspace: workspace, window: nil)
    CommandDefinitions.runTableAnalysis(context, title: "Study", spec: spec)
    let draft = try #require(workspace.analysisDraft)
    let id = try #require(draft.derivationID)
    guard case .result(let presented)? = workspace.analysisPresentation else {
        Issue.record("Expected the committed result presentation.")
        return
    }
    #expect(presented == id)
    #expect(project.state.derivations[id]?.result?.study?.counts.used == 2)
    #expect(project.state.tables.count == 1)
    #expect(workspace.activeItem == .table(table))
    workspace.openAnalysisSource(draft, project: project)
    #expect(workspace.analysisSourceSelection?.selection == .rows([0, 2], active: 0))
}

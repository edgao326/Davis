import DavisCore
import Testing
@testable import DavisUI

@MainActor
@Test func fitAndSignalFunctionBarTasksOpenPinnedNonCommittingDrafts() throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Signal", rows: 6, columns: 3)
    try state.setColumnRole(table: table, column: 0, role: .x)
    try state.setColumnRole(table: table, column: 1, role: .xError)
    try state.setColumnRole(table: table, column: 2, role: .y)
    try state.setValues(table: table, column: 0, values: [0, 1, 2, 3, 4, 5])
    try state.setValues(table: table, column: 1, values: [0, 0, 0, 0, 0, 0])
    try state.setValues(table: table, column: 2, values: [2, 3, 2, 6, 4, 8])
    let project = ProjectModel(state: state)
    let workspace = WorkspaceModel()
    workspace.open(.table(table), state: state)
    workspace.tableSelection = .cells(anchor: .init(row: 1, column: 2), active: .init(row: 5, column: 2))
    let context = CommandContext(project: project, workspace: workspace, window: nil)
    let registry = CommandRegistry.standard
    let tasks = FunctionBarTask.tasks(in: registry)
    for commandID in ["analysis.fit.wizard", "analysis.fft", "analysis.fftFilter", "analysis.smooth"] {
        let task = try #require(tasks.first(where: { $0.commandID == commandID }))
        #expect(task.group == .analyze)
        #expect(task.run(in: registry, context: context))
        #expect(project.state.derivations.isEmpty)
        let draft = try #require(workspace.analysisDraft)
        #expect(AnalysisInputReference(spec: draft.spec)?.rows == 1..<6)
        if case .fit(let spec) = draft.spec {
            #expect(spec.weighting == .none)
            #expect(draft.computePreview(in: state).result?.fitDiagnostics?.samples.weights == [1, 1, 1, 1, 1])
        } else {
            #expect(task.subgroup == "Process a Signal")
            #expect(CommandDefinitions.featureAnalysisForms.filter { $0.matches(draft.spec) }.count == 1)
            #expect(draft.computePreview(in: state).result?.statistics["usedRows"] == 5)
        }
    }
}

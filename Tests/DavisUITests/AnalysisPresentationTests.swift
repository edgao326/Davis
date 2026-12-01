import DavisCore
import Testing

@testable import DavisUI

@MainActor
@Test func analysisDraftKeepsPinnedInputAcrossNavigationAndExplicitlyReplacesIt() throws {
    let project = ProjectModel()
    let workspace = WorkspaceModel()
    let context = CommandContext(project: project, workspace: workspace, window: nil)
    let registry = CommandRegistry.standard
    #expect(CommandRegistry.run("file.newTable", registry: registry, context: context))
    let first = try #require(workspace.activeItem)
    #expect(CommandRegistry.run("file.newTable", registry: registry, context: context))
    let second = try #require(workspace.activeItem)
    workspace.open(first, state: project.state)
    workspace.tableSelection = .rows([2, 3, 4], active: 4)
    #expect(CommandRegistry.run("analysis.fit.wizard", registry: registry, context: context))
    let draft = try #require(workspace.analysisDraft)
    #expect(draft.spec.analysisDataRange?.table == first.id)
    #expect(draft.spec.analysisDataRange?.rows == 2..<5)
    #expect(project.state.derivations.isEmpty)

    draft.live = false
    #expect(draft.isDirty)
    workspace.inspectorVisible = false
    #expect(registry.command("view.nextTab")?.shortcutText == "⌃⇥")
    #expect(CommandRegistry.run("view.nextTab", registry: registry, context: context))
    #expect(workspace.activeItem == second)
    workspace.tableSelection = .rows([5, 6, 7], active: 7)
    #expect(CommandRegistry.run("view.showInspector", registry: registry, context: context))
    #expect(workspace.inspectorVisible)
    #expect(workspace.analysisDraft === draft)
    #expect(draft.spec.analysisDataRange?.table == first.id)

    let replacement = try #require(CommandDefinitions.draftUsingCurrentSelection(draft, context: context))
    workspace.requestAnalysisChange { $0.presentAnalysis(replacement) }
    #expect(workspace.pendingAnalysisChange != nil)
    workspace.finishAnalysisChange(replace: false)
    #expect(workspace.analysisDraft === draft)
    #expect(!draft.live)

    workspace.requestAnalysisChange { $0.presentAnalysis(replacement) }
    workspace.open(first, state: project.state)
    workspace.finishAnalysisChange(replace: true)
    #expect(workspace.analysisDraft === replacement)
    #expect(replacement.spec.analysisDataRange?.table == second.id)
    #expect(replacement.spec.analysisDataRange?.rows == 5..<8)
    #expect(!replacement.live)
    workspace.openAnalysisSource(replacement, project: project)
    #expect(workspace.activeItem == second)
    #expect(workspace.analysisSourceSelection?.table == second.id)
}

@MainActor
@Test func dirtyAnalysisDefersLegacyCommitAndDisjointFitSelectionIsNotWidened() throws {
    let project = ProjectModel()
    let workspace = WorkspaceModel()
    let context = CommandContext(project: project, workspace: workspace, window: nil)
    let registry = CommandRegistry.standard
    #expect(CommandRegistry.run("file.newTable", registry: registry, context: context))

    workspace.tableSelection = .rows([1, 3], active: 3)
    #expect(!CommandRegistry.run("analysis.fit.wizard", registry: registry, context: context))
    #expect(workspace.analysisDraft == nil)
    workspace.tableSelection = .columns([1], active: 1)
    #expect(CommandRegistry.run("analysis.fit.wizard", registry: registry, context: context))
    let draft = try #require(workspace.analysisDraft)
    draft.live = false

    let before = project.revision
    #expect(CommandRegistry.run("table.statisticsColumns", registry: registry, context: context))
    #expect(project.revision == before)
    #expect(workspace.analysisDraft === draft)
    workspace.finishAnalysisChange(replace: false)
    #expect(project.state.derivations.isEmpty)

    #expect(CommandRegistry.run("table.statisticsColumns", registry: registry, context: context))
    workspace.finishAnalysisChange(replace: true)
    let id = try #require(project.state.derivations.keys.first)
    #expect(project.state.derivations.count == 1)
    guard case .result(derivationID: id) = workspace.analysisPresentation else {
        Issue.record("Expected the committed result route")
        return
    }
    #expect(workspace.analysisDraft?.derivationID == id)
}

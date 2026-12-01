import DavisCore
import Foundation
import Testing

@testable import DavisUI

@Test func diagnosticMappingPinsColumnsAndSelectedRowsUntilCreate() throws {
    var state = ProjectState()
    let first = try state.addTable(name: "Lab", rows: 5, columns: 2)
    let other = try state.addTable(name: "Other table", rows: 1, columns: 1)
    state.tables[first]?.columns[0].values = .number([1, 2, 3, 4, 5])
    state.tables[first]?.columns[1].values = .text(["A", "A", "B", "B", "B"])
    let table = try #require(state.tables[first])
    var draft = DiagnosticPlotDraft(table: table, selection: .rows([0, 3], active: 0), fitIDs: [])
    #expect(draft.request == nil)
    draft.response = table.columns[0].id
    draft.group = table.columns[1].id
    let request = try #require(draft.request)
    let workspace = WorkspaceModel()
    let context = CommandContext(project: ProjectModel(state: state), workspace: workspace, window: nil)
    workspace.open(.table(other), state: context.state)
    #expect(context.state.figures.isEmpty)
    #expect(DiagnosticPlotDraft.create(request, context: context))
    let figure = try #require(context.state.figures.values.first)
    #expect(figure.diagnosticSource?.request == request)
    #expect(try request.resolve(in: context.state).y == [1, 4])
    #expect(workspace.activeItem == .figure(figure.id))
    context.project.undo()
    #expect(context.state.figures.isEmpty)
}

@Test func plotGalleryIsAvailableForFigureWithFitButNotUnrelatedFigure() throws {
    var state = ProjectState()
    let tid = try state.addTable(name: "Data", rows: 4, columns: 2)
    state.tables[tid]?.columns[0].values = .number([0, 1, 2, 3])
    state.tables[tid]?.columns[1].values = .number([1, 4, 4, 7])
    let columns = try #require(state.tables[tid]?.columns)
    let fit = try state.addDerivation(name: "Fit", spec: .fit(FitSpec(
        input: DataRange(table: tid, x: columns[0].id, y: columns[1].id), model: .linear)))
    DerivationEngine.update(&state)
    let matched = try state.addDiagnosticFigure(.residuals(fit: fit))
    let unrelated = try state.addFigure(name: "Unrelated")
    let workspace = WorkspaceModel()
    let context = CommandContext(project: ProjectModel(state: state), workspace: workspace, window: nil)
    let registry = CommandRegistry.standard
    workspace.open(.figure(unrelated), state: state)
    #expect(!CommandRegistry.run("plot.gallery", registry: registry, context: context))
    workspace.open(.figure(matched), state: state)
    #expect(DiagnosticPlotDraft.availableFits(in: context.state, for: context.activeItem) == [fit])
    #expect(CommandRegistry.run("plot.gallery", registry: registry, context: context))
    #expect(workspace.plotGalleryPresented)
    #expect(context.state.figures.count == 2)
}

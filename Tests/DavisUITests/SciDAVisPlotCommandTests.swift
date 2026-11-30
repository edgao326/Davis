import DavisCore
import DavisPlot
import Foundation
import Testing

@testable import DavisUI

@Test(arguments: ["plot.vectorsXYXY", "plot.vectorsXYAM"])
func vectorPlotCommandsRequireFourNumericColumnsAndBindThemInTableOrder(command: String) throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Field", rows: 3, columns: 5)
    state.tables[table]?.columns[4].values = .text(["a", "b", "c"])
    let ids = try #require(state.tables[table]?.columns.map(\.id))
    let workspace = WorkspaceModel()
    let context = CommandContext(project: ProjectModel(state: state), workspace: workspace, window: nil)
    let registry = CommandRegistry.standard

    workspace.open(.table(table), state: state)
    #expect(!CommandRegistry.run(command, registry: registry, context: context))
    workspace.tableSelection = .columns([0, 1, 2, 4], active: 4)
    #expect(!CommandRegistry.run(command, registry: registry, context: context))
    #expect(context.state.figures.isEmpty)

    workspace.tableSelection = .columns([0, 1, 2, 3], active: 3)
    #expect(CommandRegistry.run(command, registry: registry, context: context))
    let figureID = try #require(workspace.activeItem?.id)
    let figure = try #require(context.state.figures[figureID])
    let series = try #require(figure.layers.first?.series.first)
    #expect(figure.layers.first?.series.count == 1)
    #expect(series.kind == (command == "plot.vectorsXYAM" ? .vectorsXYAM : .vectorsXYXY))
    #expect(series.source == .columns(table: table, x: ids[0], y: ids[1], xError: nil, yError: nil, extra: [ids[2], ids[3]]))
    #expect(series.explicitColumnBindings == true)
}

@Test func stackedHistogramCreatesAlignedPanelsWithIndependentBins() throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Distributions", rows: 3, columns: 4)
    state.tables[table]?.columns[1].values = .number([1, 2, 3])
    state.tables[table]?.columns[2].values = .text(["a", "b", "c"])
    state.tables[table]?.columns[3].values = .number([10, 20, 30])
    let columns = try #require(state.tables[table]?.columns)
    let workspace = WorkspaceModel()
    let context = CommandContext(project: ProjectModel(state: state), workspace: workspace, window: nil)
    let registry = CommandRegistry.standard

    workspace.open(.table(table), state: state)
    workspace.tableSelection = .columns([0, 1, 2], active: 2)
    #expect(!CommandRegistry.run("plot.stackedHistogram", registry: registry, context: context))
    workspace.tableSelection = .columns([1, 2, 3], active: 3)
    #expect(CommandRegistry.run("plot.stackedHistogram", registry: registry, context: context))
    let figureID = try #require(workspace.activeItem?.id)
    let figure = try #require(context.state.figures[figureID])
    #expect(figure.layers.count == 2)
    #expect(figure.layers.map { $0.series.map(\.kind) } == [[.histogram], [.histogram]])
    #expect(Set(figure.layers.map(\.id)).count == 2)
    #expect(figure.layers.allSatisfy { !$0.legend.visible })
    #expect(figure.layers.map(\.bottom.title) == [columns[1].axisTitle, columns[3].axisTitle])
    let layouts = FigureLayout.compute(figure, data: context.state)
    #expect(layouts[0].plotRect.minY > layouts[1].plotRect.maxY)
    #expect(layouts[0].plotRect.minX == layouts[1].plotRect.minX)
    let first = try #require(figure.layers[0].series.first)
    let second = try #require(figure.layers[1].series.first)
    let firstBins = HistogramGeometry.bins(for: first, data: context.state)
    let secondBins = HistogramGeometry.bins(for: second, data: context.state)
    #expect(firstBins.reduce(0) { $0 + $1.count } == 3)
    #expect(secondBins.reduce(0) { $0 + $1.count } == 3)
    #expect(try #require(firstBins.last).right < (try #require(secondBins.first)).left)
}

@Test(arguments: ["plot.stepsVertical", "plot.stepsHorizontal"])
func stepPlotCommandsDrawDifferentFirstSegments(command: String) throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Signal", rows: 2, columns: 2)
    state.tables[table]?.columns[0].values = .number([1, 2])
    state.tables[table]?.columns[1].values = .number([2, 4])
    let workspace = WorkspaceModel()
    let context = CommandContext(project: ProjectModel(state: state), workspace: workspace, window: nil)
    workspace.open(.table(table), state: state)
    #expect(CommandRegistry.run(command, registry: .standard, context: context))
    let figureID = try #require(workspace.activeItem?.id)
    let figure = try #require(context.state.figures[figureID])
    let layer = try #require(figure.layers.first)
    let series = try #require(layer.series.first)
    let scene = SceneBuilder.build(figure, data: context.state)
    let item = try #require(scene.items.first { $0.element == .series(layer: layer.id, id: series.id) })
    guard case .path(let path) = item.shape, path.commands.count >= 2,
        case .move(let start) = path.commands[0], case .line(let corner) = path.commands[1] else {
        Issue.record("Expected a step path")
        return
    }
    if command == "plot.stepsVertical" {
        #expect(corner.x == start.x)
        #expect(corner.y != start.y)
    } else {
        #expect(corner.y == start.y)
        #expect(corner.x != start.x)
    }
}

@Test func addTimeStampAddsAnEditableUndoableTextLabelToTheSelectedLayer() throws {
    var state = ProjectState()
    let figure = try state.addFigure(name: "Plot")
    let layer = try state.addLayer(figure: figure)
    let project = ProjectModel(state: state)
    let workspace = WorkspaceModel()
    let context = CommandContext(project: project, workspace: workspace, window: nil)
    #expect(!CommandRegistry.run("figure.addTimeStamp", registry: .standard, context: context))
    workspace.open(.figure(figure), state: state)
    workspace.figureSelection = .layer(layer)
    let date = Date(timeIntervalSince1970: 1_700_000_000)
    CommandDefinitions.addTimeStamp(context: context, date: date)
    let annotations = try #require(context.state.figures[figure]?.layers.last?.annotations)
    let text = try #require(annotations.first)
    guard case .text(let label) = text else {
        Issue.record("Expected a plain text time stamp")
        return
    }
    #expect(context.state.figures[figure]?.layers.first?.annotations.isEmpty == true)
    #expect(label.text == date.formatted(date: .abbreviated, time: .standard))
    #expect(label.pageCoordinates)
    #expect(workspace.figureSelection == .annotation(layer: layer, id: label.id))
    project.undo()
    #expect(context.state.figures[figure]?.layers.last?.annotations.isEmpty == true)
}

import DavisCore
import Testing

@testable import DavisUI

@Test func plot3DCommandsCreateFiguresFromSelectedColumnsAndMatrix() throws {
    var state = ProjectState()
    let table = try state.addTable(name: "T", rows: 3, columns: 4)
    let matrix = try state.addMatrix(name: "M", rows: 2, columns: 2)
    let ids = try #require(state.tables[table]?.columns.map(\.id))
    let project = ProjectModel(state: state)
    let workspace = WorkspaceModel()
    let context = CommandContext(project: project, workspace: workspace, window: nil)
    let registry = CommandRegistry.standard

    #expect(!CommandRegistry.run("plot.xyz.line", registry: registry, context: context))
    workspace.open(.table(table), state: context.state)
    workspace.tableSelection = .columns(Set([0, 2, 3]), active: 0)
    #expect(CommandRegistry.run("plot.xyz.line", registry: registry, context: context))
    let figure = try #require(workspace.activeItem)
    #expect(context.state.figures[figure.id]?.plot3D?.source ==
            .columns(table: table, x: ids[0], y: ids[2], z: ids[3], style: .line))

    workspace.open(.matrix(matrix), state: context.state)
    #expect(CommandRegistry.run("plot.surfaceMatrix", registry: registry, context: context))
    let surface = try #require(workspace.activeItem)
    #expect(context.state.figures[surface.id]?.plot3D?.source == .matrix(matrix))
    #expect(CommandRegistry.run("plot.surfaceFunction", registry: registry, context: context))
    #expect(workspace.surfaceFunctionPresented)
}

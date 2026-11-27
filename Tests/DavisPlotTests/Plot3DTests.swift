import DavisCore
import Foundation
import Testing

@testable import DavisPlot

@Test func orthographicProjectionRotatesZoomsAndPreservesDepth() {
    var camera = Plot3DCamera()
    camera.azimuth = 0
    camera.elevation = 0
    let p = PlotPoint3D(1, 2, 3)
    #expect(Projection3D(camera).project(p) == ProjectedPoint3D(x: 1, y: 3, depth: 2))
    camera.rotate(horizontal: 90, vertical: 0)
    camera.magnify(by: 2)
    let rotated = Projection3D(camera).project(p)
    #expect(abs(rotated.x + 4) < 1e-12)
    #expect(abs(rotated.y - 6) < 1e-12)
    #expect(abs(rotated.depth - 1) < 1e-12)
}

@Test func plot3DResolvesLiveMatrixAndTwoVariableFunction() throws {
    var project = ProjectState()
    let id = try project.addMatrix(name: "M", rows: 2, columns: 2)
    project.matrices[id]?.xFrom = -1
    project.matrices[id]?.xTo = 1
    project.matrices[id]?.yFrom = 4
    project.matrices[id]?.yTo = 8
    project.matrices[id]?.values = [1, .nan, 4, 7]
    let matrix = Plot3DData.resolve(.matrix(id), data: project)
    #expect(matrix.columns == 2)
    #expect(matrix.points == [.init(-1, 4, 1), nil, .init(-1, 8, 4), .init(1, 8, 7)])

    let function = SurfaceFunction(expression: "x+2*y", xFrom: -1, xTo: 1, yFrom: 4, yTo: 8, columns: 2, rows: 2)
    try function.validate()
    let sampled = Plot3DData.resolve(.function(function), data: project)
    #expect(sampled.points == [.init(-1, 4, 7), .init(1, 4, 9), .init(-1, 8, 15), .init(1, 8, 17)])
    var bad = function
    bad.expression = "x+q"
    #expect(throws: (any Error).self) { try bad.validate() }
}

@Test func xyzSceneStylesUseFiniteRowsAndBreakLinesAtGaps() throws {
    var project = ProjectState()
    let tableID = try project.addTable(name: "T", rows: 4, columns: 3)
    var table = try #require(project.tables[tableID])
    table.columns[0].values = .number([1, 2, 3, 4])
    table.columns[1].values = .number([2, 3, .nan, 5])
    table.columns[2].values = .number([-3, 2, 7, 8])
    project.tables[tableID] = table
    let ids = table.columns.map(\.id)
    var figure = Figure(id: UUID(), name: "XYZ")
    for (style, expectedPaths) in [(XYZPlotStyle.scatter, 3), (.line, 2), (.bars, 18)] {
        let source = Plot3DSource.columns(table: tableID, x: ids[0], y: ids[1], z: ids[2], style: style)
        let resolved = Plot3DData.resolve(source, data: project)
        #expect(resolved.points == [.init(1, 2, -3), .init(2, 3, 2), nil, .init(4, 5, 8)])
        var plot = Plot3D(source: source)
        plot.showsAxes = false
        plot.showsColorLegend = false
        figure.plot3D = plot
        let scene = SceneBuilder.build(figure, data: project)
        let paths = scene.items.filter {
            if case .path = $0.shape { return $0.element != .figure }
            return false
        }
        #expect(paths.count == expectedPaths)
    }
}

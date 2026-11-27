import DavisCore
import DavisIO
import Foundation
import Testing

@Test func plot3DProjectCodecRoundTrip() throws {
    var state = ProjectState()
    let matrix = try state.addMatrix(name: "Matrix", rows: 2, columns: 2)
    let table = try state.addTable(name: "Table", rows: 2, columns: 3)
    let columns = try #require(state.tables[table]?.columns.map(\.id))
    let sources: [Plot3DSource] = [
        .matrix(matrix),
        .function(SurfaceFunction(expression: "sin(x)*cos(y)", xFrom: -2, xTo: 2, yFrom: 0, yTo: 4)),
        .columns(table: table, x: columns[0], y: columns[1], z: columns[2], style: .bars),
    ]
    for (index, source) in sources.enumerated() {
        let id = try state.addFigure(name: "3D \(index)")
        var plot = Plot3D(source: source)
        plot.zTitle = "Height"
        plot.colorMap.name = "magma"
        plot.camera.rotate(horizontal: 15, vertical: 10)
        plot.camera.magnify(by: 1.5)
        state.figures[id]?.plot3D = plot
        if let dependency = source.dependency {
            #expect(state.dependents(of: dependency).contains(.figure(id)))
        }
    }
    let oldFigure = try state.addFigure(name: "2D")
    let files = try ProjectCodec.encode(state, workspace: WorkspaceState())
    let (decoded, _, warnings) = try ProjectCodec.decode(files)
    #expect(warnings.isEmpty)
    #expect(decoded == state)
    #expect(decoded.figures[oldFigure]?.plot3D == nil)
}

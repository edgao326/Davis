import DavisCore
import DavisPlot
import Foundation
import Testing

@Test func diagnosticFiguresRenderAndExportLiveGroupedLabelsAndZeroLine() throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Data", rows: 4, columns: 3)
    state.tables[table]?.columns[0].values = .number([0, 1, 2, 3])
    state.tables[table]?.columns[1].values = .number([1, 4, 4, 7])
    state.tables[table]?.columns[2].values = .text(["Control", "Control", "Treatment", "Treatment"])
    let columns = try #require(state.tables[table]?.columns)
    let grouped = try state.addDiagnosticFigure(
        .groupedBox(table: table, response: columns[1].id, group: columns[2].id, scope: .all))
    let qq = try state.addDiagnosticFigure(.normalQQ(table: table, response: columns[1].id, scope: .all))
    let fit = try state.addDerivation(name: "Fit", spec: .fit(FitSpec(
        input: DataRange(table: table, x: columns[0].id, y: columns[1].id), model: .linear)))
    DerivationEngine.update(&state)
    let residual = try state.addDiagnosticFigure(.residuals(fit: fit))
    for id in [grouped, qq, residual] {
        let figure = try #require(state.figures[id])
        let scene = SceneBuilder.build(figure, data: state)
        let svg = FigureExport.svg(scene)
        #expect(svg.contains("<path"))
        #expect(FigureExport.pdf(scene).starts(with: Data("%PDF".utf8)))
        let layer = try #require(figure.layers.first)
        let first = try #require(layer.series.first)
        #expect(scene.items.contains {
            switch $0.element {
            case .series(let layerID, let seriesID), .point(let layerID, let seriesID, _):
                return layerID == layer.id && seriesID == first.id
            default:
                return false
            }
        })
        if id == grouped {
            #expect(svg.contains("Control"))
            #expect(svg.contains("Treatment"))
            try state.setCell(table: table, column: 2, row: 0, text: "NewGroup")
            #expect(FigureExport.svg(SceneBuilder.build(figure, data: state)).contains("NewGroup"))
        } else if id == residual {
            #expect(first.kind == .line)
            #expect(first.style.line.dash == .dashed)
            let line = SeriesGeometry.extractXY(first, data: state).compactMap { $0 }
            #expect(line.map(\.x) == [0, 3])
            #expect(line.map(\.y) == [0, 0])
        }
    }
}

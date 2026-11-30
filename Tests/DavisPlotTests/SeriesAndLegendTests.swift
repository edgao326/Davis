import CoreGraphics
import DavisCore
import DavisNumerics
import DavisPlot
import Foundation
import Testing

@Suite("SeriesAndLegendTests")
struct SeriesAndLegendTests {
    @Test func decimationAndMappingAcceptExtremeCoordinates() {
        let points = (0..<15).map { CGPoint(x: $0, y: $0) }
        #expect(Decimation.decimate(points, plotWidth: .infinity) == points)
        #expect(Decimation.decimate([], plotWidth: 1).isEmpty)
        let map = ScaleMap(domainMin: -.greatestFiniteMagnitude, domainMax: .greatestFiniteMagnitude)
        #expect(map.toPlot(0) == 50)
        #expect(map.toPlot(.greatestFiniteMagnitude) == 100)
        #expect(map.toData(50) == 0)
    }
    @Test func lineThroughUnitSquareMapsToPlotDiagonal() throws {
        var state = ProjectState()
        let tid = try state.addTable(name: "T", rows: 2, columns: 2)
        state.tables[tid]?.columns[0].values = .number([0, 1])
        state.tables[tid]?.columns[1].values = .number([0, 1])
        let xID = try #require(state.tables[tid]?.columns[0].id)
        let yID = try #require(state.tables[tid]?.columns[1].id)

        var fig = Figure(id: UUID(), name: "F")
        fig.layers[0].bottom.autoRange = false
        fig.layers[0].bottom.min = 0
        fig.layers[0].bottom.max = 1
        fig.layers[0].left.autoRange = false
        fig.layers[0].left.min = 0
        fig.layers[0].left.max = 1
        let sid = UUID()
        fig.layers[0].series = [
            Series(
                id: sid, label: "line", kind: .line,
                source: .columns(table: tid, x: xID, y: yID, xError: nil, yError: nil, extra: []))
        ]

        let scene = SceneBuilder.build(fig, data: state)
        let plot = try #require(scene.layers.first?.plotRect)
        let item = try #require(scene.items.first(where: {
            if case .series(_, let id) = $0.element, id == sid { return true }
            return false
        }))
        if case .path(let path) = item.shape {
            #expect(path.commands.count == 2)
            if case .move(let a) = path.commands[0], case .line(let b) = path.commands[1] {
                #expect(abs(a.x - plot.minX) < 1e-6 && abs(a.y - plot.minY) < 1e-6)
                #expect(abs(b.x - plot.maxX) < 1e-6 && abs(b.y - plot.maxY) < 1e-6)
            } else {
                Issue.record("Expected move + line")
            }
        }
    }

    @Test func nanSplitsLineIntoTwoSubpaths() throws {
        var state = ProjectState()
        let tid = try state.addTable(name: "T", rows: 5, columns: 2)
        state.tables[tid]?.columns[0].values = .number([0, 1, 2, 3, 4])
        state.tables[tid]?.columns[1].values = .number([1, 2, .nan, 4, 5])
        let xID = try #require(state.tables[tid]?.columns[0].id)
        let yID = try #require(state.tables[tid]?.columns[1].id)

        let series = Series(
            id: UUID(), label: "s", kind: .line,
            source: .columns(table: tid, x: xID, y: yID, xError: nil, yError: nil, extra: []))
        let pts = SeriesGeometry.extractXY(series, data: state)
        let xMap = ScaleMap(domainMin: 0, domainMax: 4, rangeMin: 0, rangeMax: 100)
        let yMap = ScaleMap(domainMin: 0, domainMax: 5, rangeMin: 0, rangeMax: 100)
        let path = SeriesGeometry.polylinePath(points: pts, xMap: xMap, yMap: yMap, plotWidth: 100)
        let moveCount = path.commands.filter {
            if case .move = $0 { return true }
            return false
        }.count
        #expect(moveCount == 2)
    }

    @Test func errorBarGeometryMapsDataUnitsAndCapWidth() throws {
        let pt = XYPoint(row: 0, x: 5, y: 5, xErr: 1, yErr: 2)
        let xMap = ScaleMap(domainMin: 0, domainMax: 10, rangeMin: 0, rangeMax: 100)
        let yMap = ScaleMap(domainMin: 0, domainMax: 10, rangeMin: 0, rangeMax: 100)
        var style = ErrorBarStyle()
        style.cap = 6
        let path = SeriesGeometry.errorBarsPath(points: [pt], style: style, xMap: xMap, yMap: yMap)
        let box = path.boundingBox
        // X error: 5 ± 1 -> 40..60; Y error: 5 ± 2 -> 30..70.
        #expect(abs(box.minX - 40) < 1e-6)
        #expect(abs(box.maxX - 60) < 1e-6)
        #expect(abs(box.minY - 30) < 1e-6)
        #expect(abs(box.maxY - 70) < 1e-6)
    }

    @Test func legendShowsOnlyVisibleSeries() throws {
        var state = ProjectState()
        let tid = try state.addTable(name: "T", rows: 2, columns: 2)
        state.tables[tid]?.columns[0].values = .number([0, 1])
        state.tables[tid]?.columns[1].values = .number([0, 1])
        let xID = try #require(state.tables[tid]?.columns[0].id)
        let yID = try #require(state.tables[tid]?.columns[1].id)

        var s1 = Series(
            id: UUID(), label: "Visible", kind: .line,
            source: .columns(table: tid, x: xID, y: yID, xError: nil, yError: nil, extra: []))
        var s2 = Series(
            id: UUID(), label: "Hidden", kind: .scatter,
            source: .columns(table: tid, x: xID, y: yID, xError: nil, yError: nil, extra: []))
        s1.visible = true
        s2.visible = false

        var fig = Figure(id: UUID(), name: "F")
        fig.layers[0].series = [s1, s2]
        let scene = SceneBuilder.build(fig, data: state)
        let legendTexts = scene.items.compactMap { item -> String? in
            guard case .legend = item.element, case .text(let block, _, _, _) = item.shape else {
                return nil
            }
            return block.plainText
        }
        #expect(legendTexts == ["Visible"])
    }

    @Test func functionSeriesSamplesQuadraticExactly() {
        let pts = FunctionSampler.sample(.cartesian(expression: "x^2", from: 0, to: 2, points: 3))
        #expect(pts.count == 3)
        #expect(abs(pts[0].x - 0) < 1e-9 && abs(pts[0].y - 0) < 1e-9)
        #expect(abs(pts[1].x - 1) < 1e-9 && abs(pts[1].y - 1) < 1e-9)
        #expect(abs(pts[2].x - 2) < 1e-9 && abs(pts[2].y - 4) < 1e-9)
    }

    @Test func customFontsAndLegendPositionReachScene() throws {
        var state = ProjectState()
        let table = try state.addTable(name: "T", rows: 2, columns: 2)
        state.tables[table]?.columns[0].values = .number([0, 1])
        state.tables[table]?.columns[1].values = .number([0, 1])
        let x = try #require(state.tables[table]?.columns[0].id)
        let y = try #require(state.tables[table]?.columns[1].id)
        var series = Series(
            id: UUID(), label: "Series", kind: .lineSymbol,
            source: .columns(table: table, x: x, y: y, xError: nil, yError: nil, extra: []))
        series.style.line = LineStyle(visible: true, color: RGBA(0, 0, 1), width: 3, dash: .dashed)
        series.style.symbol.shape = .triangleRight
        series.style.symbol.edge = RGBA(1, 0, 0)
        series.style.symbol.edgeWidth = 2

        var figure = Figure(id: UUID(), name: "F")
        figure.layers[0].series = [series]
        figure.layers[0].title = "Title"
        figure.layers[0].titleFont = FigureFont(family: "Times New Roman", size: 19, italic: true)
        figure.layers[0].bottom.title = "Bottom"
        figure.layers[0].bottom.titleFont = FigureFont(family: "Menlo", size: 17, bold: true)
        figure.layers[0].bottom.tickFont = FigureFont(family: "Menlo", size: 9)
        figure.layers[0].legend.position = .custom(x: 0.25, y: 0.75)
        figure.layers[0].legend.font = FigureFont(family: "Georgia", size: 15)
        figure.layers[0].legend.labels = [series.id: "Legacy label"]
        figure.layers[0].legend.framed = true

        let scene = SceneBuilder.build(figure, data: state)
        let plot = try #require(scene.layers.first?.plotRect)
        let text = scene.items.compactMap { item -> TextBlock? in
            if case .text(let block, _, _, _) = item.shape { return block }
            return nil
        }
        #expect(text.contains { $0.plainText == "Title" && $0.runs.first?.italic == true && $0.runs.first?.fontSize == 19 })
        #expect(text.contains { $0.plainText == "Bottom" && $0.fontFamily == "Menlo" && $0.runs.first?.fontSize == 17 })
        #expect(text.contains { $0.plainText == "0" && $0.fontFamily == "Menlo" && $0.runs.first?.fontSize == 9 })
        #expect(text.contains { $0.plainText == "Legacy label" && $0.fontFamily == "Georgia" && $0.runs.first?.fontSize == 15 })
        let frame = try #require(scene.items.first {
            if case .legend = $0.element { return $0.fill == figure.background }
            return false
        })
        guard case .path(let path) = frame.shape else { Issue.record("Expected the legend frame"); return }
        #expect(abs(path.boundingBox.minX - (plot.minX + plot.width * 0.25)) < 1e-8)
        #expect(abs(path.boundingBox.maxY - (plot.minY + plot.height * 0.75)) < 1e-8)
        #expect(scene.items.contains {
            if case .series = $0.element {
                return $0.stroke?.width == 3 && $0.stroke?.dash == .dashed && $0.stroke?.color == RGBA(0, 0, 1)
            }
            return false
        })
        #expect(scene.items.contains {
            if case .point = $0.element { return $0.stroke?.width == 2 && $0.stroke?.color == RGBA(1, 0, 0) }
            return false
        })
    }

    @Test func decimationOfOneMillionPointsPreservesExtremaAndCapsVertices() {
        let n = 1_000_000
        var pts: [CGPoint] = []
        pts.reserveCapacity(n)
        for i in 0..<n {
            let x = CGFloat(i) / CGFloat(n - 1) * 400
            var y = sin(CGFloat(i) * 0.01) * 50
            if i == 123_456 { y = -999 }
            if i == 789_012 { y = 888 }
            pts.append(CGPoint(x: x, y: y))
        }
        let dec = Decimation.decimate(pts, plotWidth: 400)
        #expect(dec.count <= 4 * 400 * 2)
        let minY = dec.map(\.y).min() ?? 0
        let maxY = dec.map(\.y).max() ?? 0
        #expect(minY == -999)
        #expect(maxY == 888)
    }
}

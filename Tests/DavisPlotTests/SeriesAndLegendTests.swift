import CoreGraphics
import DavisCore
import DavisNumerics
import DavisPlot
import Foundation
import Testing

@Suite("SeriesAndLegendTests")
struct SeriesAndLegendTests {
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

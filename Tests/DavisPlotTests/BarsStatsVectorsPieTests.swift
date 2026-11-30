import CoreGraphics
import DavisCore
import DavisNumerics
@testable import DavisPlot
import Foundation
import Testing

@Suite("BarsStatsVectorsPieTests")
struct BarsStatsVectorsPieTests {
    @Test func vectorModesResolveEndpointsAndOmitMaskedOrEmptyRows() throws {
        var state = ProjectState()
        let id = try state.addTable(name: "Field", rows: 3, columns: 4)
        state.tables[id]?.columns[0].values = .number([2, .nan, 4])
        state.tables[id]?.columns[1].values = .number([3, 4, 5])
        state.tables[id]?.columns[2].values = .number([0, 0, 0])
        state.tables[id]?.columns[3].values = .number([5, 9, 8])
        state.tables[id]?.columns[3].masked.insert(2)
        let table = try #require(state.tables[id])
        let columns = table.columns.map(\.id)
        let xyxy = try #require(PlotFactory.series(kind: .vectorsXYXY, table: table, columns: columns).first)
        let xyam = try #require(PlotFactory.series(kind: .vectorsXYAM, table: table, columns: columns).first)
        #expect(VectorGeometry.endpoints(for: xyxy, data: state) == [.init(x1: 2, y1: 3, x2: 0, y2: 5)])
        #expect(VectorGeometry.endpoints(for: xyam, data: state) == [.init(x1: 2, y1: 3, x2: 7, y2: 3)])
    }

    @Test func histogramBarHeightsEqualReferenceCounts() throws {
        // Same fixture as DavisNumericsTests histogram group.
        let values = ReferenceData.S03().y
        var state = ProjectState()
        let tid = try state.addTable(name: "T", rows: values.count, columns: 1)
        state.tables[tid]?.columns[0].values = .number(values)
        let yID = try #require(state.tables[tid]?.columns[0].id)

        var series = Series(
            id: UUID(), label: "Hist", kind: .histogram,
            source: .columns(table: tid, x: nil, y: yID, xError: nil, yError: nil, extra: []))
        series.style.histogram.automatic = false
        series.style.histogram.begin = 0
        series.style.histogram.end = 10
        series.style.histogram.binSize = 2

        let bins = HistogramGeometry.bins(for: series, data: state)
        let expected = Statistics.histogram(values, begin: 0, end: 10, binSize: 2)
        #expect(bins.map(\.count) == expected)
    }

    @Test func boxStatisticsEqualReferencePercentiles() throws {
        let values = ReferenceData.S03().y
        let stats = try #require(BoxStatistics.compute(values))
        #expect(abs(stats.p5 - Statistics.percentile(values, 5)) < 1e-12)
        #expect(abs(stats.p25 - Statistics.percentile(values, 25)) < 1e-12)
        #expect(abs(stats.median - Statistics.percentile(values, 50)) < 1e-12)
        #expect(abs(stats.p75 - Statistics.percentile(values, 75)) < 1e-12)
        #expect(abs(stats.p95 - Statistics.percentile(values, 95)) < 1e-12)
        #expect(abs(stats.mean - Statistics.summary(values).mean) < 1e-12)
    }

    @Test func invalidManualHistogramBoundsFallBackToAutomaticBins() throws {
        var state = ProjectState()
        let tid = try state.addTable(name: "Data", rows: 4, columns: 1)
        try state.setColumnRole(table: tid, column: 0, role: .y)
        state.tables[tid]?.columns[0].values = .number([1, 2, 3, 4])
        let table = try #require(state.tables[tid])
        var series = try #require(PlotFactory.series(kind: .histogram, table: table, columns: [table.columns[0].id]).first)
        let automatic = HistogramGeometry.bins(for: series, data: state)
        series.style.histogram.automatic = false
        series.style.histogram.begin = 0
        series.style.histogram.end = 10
        series.style.histogram.binSize = 0.000001
        #expect(HistogramGeometry.bins(for: series, data: state) == automatic)
        series.style.histogram.binSize = 4
        let manual = HistogramGeometry.bins(for: series, data: state)
        #expect(manual.map(\.left) == [0, 4, 8])
        #expect(manual.map(\.right) == [4, 8, 10])
        #expect(manual.map(\.count) == [3, 1, 0])
    }

    @Test func modernHistogramHasPageColoredBinDividers() throws {
        var state = ProjectState()
        let tid = try state.addTable(name: "Data", rows: 4, columns: 2)
        state.tables[tid]?.columns[1].values = .number([1, 2, 3, 4])
        let table = try #require(state.tables[tid])
        let figure = PlotFactory.figure(kind: .histogram, table: table, columns: [table.columns[1].id], theme: .modern)
        let dividers = SceneBuilder.build(figure, data: state).items.compactMap {
            if case .point = $0.element { return $0.stroke }
            return nil
        }
        #expect(!dividers.isEmpty)
        #expect(dividers.allSatisfy {
            $0.color == figure.background && $0.width == FigureTheme.modern.histogramEdgeWidth
        })
    }

    @Test func twoColumnSeriesGiveSixNonOverlappingBarsInThreeGroups() throws {
        var state = ProjectState()
        let tid = try state.addTable(name: "T", rows: 3, columns: 3)
        state.tables[tid]?.columns[0].values = .number([1, 2, 3])
        state.tables[tid]?.columns[1].values = .number([4, 6, 5])
        state.tables[tid]?.columns[2].values = .number([3, 7, 2])
        let xID = try #require(state.tables[tid]?.columns[0].id)
        let y1ID = try #require(state.tables[tid]?.columns[1].id)
        let y2ID = try #require(state.tables[tid]?.columns[2].id)

        let s1 = Series(
            id: UUID(), label: "A", kind: .columns,
            source: .columns(table: tid, x: xID, y: y1ID, xError: nil, yError: nil, extra: []))
        let s2 = Series(
            id: UUID(), label: "B", kind: .columns,
            source: .columns(table: tid, x: xID, y: y2ID, xError: nil, yError: nil, extra: []))

        var fig = Figure(id: UUID(), name: "Bars")
        fig.layers[0].series = [s1, s2]
        let scene = SceneBuilder.build(fig, data: state)
        let barRects: [CGRect] = scene.items.compactMap { item in
            guard case .point = item.element, case .path(let p) = item.shape else { return nil }
            return p.boundingBox
        }
        #expect(barRects.count == 6)
        // Verify no two bars overlap in X (allowing touching edges).
        for i in 0..<barRects.count {
            for j in (i + 1)..<barRects.count {
                let a = barRects[i]
                let b = barRects[j]
                let overlapX = min(a.maxX, b.maxX) - max(a.minX, b.minX)
                #expect(overlapX <= 1e-6)
            }
        }
    }

    @Test func pieSectorAnglesSumToTwoPi() throws {
        var state = ProjectState()
        let tid = try state.addTable(name: "P", rows: 4, columns: 2)
        state.tables[tid]?.columns[0].values = .text(["A", "B", "C", "D"])
        state.tables[tid]?.columns[1].values = .number([10, 20, 30, 40])
        let xID = try #require(state.tables[tid]?.columns[0].id)
        let yID = try #require(state.tables[tid]?.columns[1].id)

        let s = Series(
            id: UUID(), label: "Share", kind: .pie,
            source: .columns(table: tid, x: xID, y: yID, xError: nil, yError: nil, extra: []))
        let slices = PieGeometry.slices(for: s, data: state)
        #expect(slices.count == 4)
        let sum = slices.reduce(0.0) { $0 + $1.sweepAngle }
        #expect(abs(sum - 2.0 * Double.pi) < 1e-12)
    }

    @Test func pieSliceColorsMatchTheLegendWithoutCartesianAxes() throws {
        var state = ProjectState()
        let id = try state.addTable(name: "Shares", rows: 3, columns: 2)
        state.tables[id]?.columns[0].values = .number([1, 2, 3])
        state.tables[id]?.columns[1].values = .number([10, 20, 30])
        let table = try #require(state.tables[id])
        var figure = PlotFactory.figure(kind: .pie, table: table, columns: [table.columns[1].id], theme: .modern)
        figure.layers[0].legend.visible = true
        let scene = SceneBuilder.build(figure, data: state)
        let slices = scene.items.filter {
            if case .point = $0.element { return true }
            return false
        }
        let legendColors = scene.items.compactMap {
            if case .legend = $0.element { return $0.fill }
            return nil
        }
        #expect(slices.compactMap(\.fill) == Array(FigureTheme.modern.seriesColors.prefix(3)))
        #expect(legendColors == slices.compactMap(\.fill))
        #expect(slices.allSatisfy { $0.stroke?.color == figure.background })
        #expect(!scene.items.contains {
            switch $0.element {
            case .axis, .grid: return true
            default: return false
            }
        })
    }
}

import CoreGraphics
import DavisCore
import DavisNumerics
import DavisPlot
import Foundation
import Testing

@Suite("BarsStatsVectorsPieTests")
struct BarsStatsVectorsPieTests {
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
}

import DavisCore
import DavisNumerics
import Foundation

extension FigureLayout {
    static func resolveRanges(
        layer: Layer, data: DataProvider, diagnosticTable: UUID? = nil
    ) -> (bottom: (Double, Double), left: (Double, Double), top: (Double, Double), right: (Double, Double)) {
        var horizontal = [AxisExtent(axis: layer.bottom), AxisExtent(axis: layer.top)]
        var vertical = [AxisExtent(axis: layer.left), AxisExtent(axis: layer.right)]
        for series in layer.series where series.visible {
            let x = series.xAxis == .bottom ? 0 : 1
            let y = series.yAxis == .left ? 0 : 1
            guard horizontal[x].axis.autoRange || vertical[y].axis.autoRange else { continue }
            includeSeries(series, data: data, x: &horizontal[x], y: &vertical[y])
            if series.kind == .scatter, case .columns(let table, _, _, _, _, _) = series.source,
                table == diagnosticTable
            {
                horizontal[x].padEdges = true
                vertical[y].padEdges = true
            }
        }
        return (horizontal[0].range, vertical[0].range, horizontal[1].range, vertical[1].range)
    }

    private static func includeSeries(
        _ series: Series, data: DataProvider, x: inout AxisExtent, y: inout AxisExtent
    ) {
        switch series.kind {
        case .line, .scatter, .lineSymbol, .spline, .stepsVertical, .stepsHorizontal, .dropLines, .area:
            for case let point? in SeriesGeometry.extractXY(series, data: data) {
                guard x.accepts(point.x), y.accepts(point.y) else { continue }
                x.include(point.x)
                y.include(point.y)
                if series.kind != .area {
                    x.includeErrorBar(at: point.x, error: point.xErr, style: series.style.errorBars)
                    y.includeErrorBar(at: point.y, error: point.yErr, style: series.style.errorBars)
                }
            }
        case .columns, .bars:
            let points = SeriesGeometry.extractXY(series, data: data).compactMap { $0 }
            let pad = SceneBuilder.minSpacing(points.map(\.x)) * 0.6
            if series.kind == .columns {
                includeBars(points, pad: pad, category: &x, value: &y)
            } else {
                includeBars(points, pad: pad, category: &y, value: &x)
            }
        case .histogram:
            for bin in HistogramGeometry.bins(for: series, data: data) {
                x.include(bin.left)
                x.include(bin.right)
                y.include(0)
                y.include(Double(bin.count))
            }
        case .box:
            y.padEdges = true
            for box in BoxStatistics.columns(for: series, data: data) {
                x.include(box.position - 0.5)
                x.include(box.position + 0.5)
                for value in box.values { y.include(value) }
            }
        case .vectorsXYXY, .vectorsXYAM:
            for vector in VectorGeometry.endpoints(for: series, data: data) {
                guard x.accepts(vector.x1), x.accepts(vector.x2),
                    y.accepts(vector.y1), y.accepts(vector.y2)
                else { continue }
                x.include(vector.x1)
                x.include(vector.x2)
                y.include(vector.y1)
                y.include(vector.y2)
            }
        case .pie:
            break
        case .heatmap, .grayscale, .contour, .contourFilled:
            if case .matrix(let id) = series.source, let matrix = data.matrix(id),
                x.accepts(matrix.xFrom), x.accepts(matrix.xTo),
                y.accepts(matrix.yFrom), y.accepts(matrix.yTo)
            {
                x.include(matrix.xFrom)
                x.include(matrix.xTo)
                y.include(matrix.yFrom)
                y.include(matrix.yTo)
            }
        }
    }

    private static func includeBars(
        _ points: [XYPoint], pad: Double, category: inout AxisExtent, value: inout AxisExtent
    ) {
        for point in points {
            guard category.accepts(point.x), value.accepts(point.y) else { continue }
            category.include(point.x)
            category.include(point.x - pad)
            category.include(point.x + pad)
            value.include(0)
            value.include(point.y)
        }
    }

    private struct AxisExtent {
        let axis: Axis
        var padEdges = false
        private var lo = Double.infinity
        private var hi = -Double.infinity

        init(axis: Axis) { self.axis = axis }

        func accepts(_ value: Double) -> Bool {
            value.isFinite && (axis.scale != .log10 || value > 0)
        }

        mutating func include(_ value: Double) {
            guard axis.autoRange, accepts(value) else { return }
            lo = min(lo, value)
            hi = max(hi, value)
        }

        mutating func includeErrorBar(at value: Double, error: Double?, style: ErrorBarStyle) {
            guard axis.autoRange, let error else { return }
            let lower = style.minus ? value - error : value
            let upper = style.plus ? value + error : value
            guard accepts(lower), accepts(upper) else { return }
            include(lower)
            include(upper)
        }

        var range: (Double, Double) {
            if !axis.autoRange { return (axis.min, axis.max) }
            guard lo.isFinite, hi.isFinite else {
                return axis.scale == .log10 ? (1, 100) : (axis.min, axis.max)
            }
            if axis.scale == .log10 {
                let lowDec = floor(log10(lo))
                let highDec = ceil(log10(hi))
                let adjustedHigh = highDec <= lowDec ? lowDec + 1 : highDec
                let lower = min(lo, max(Double.leastNonzeroMagnitude, pow(10.0, lowDec)))
                let upper = max(hi, min(Double.greatestFiniteMagnitude, pow(10.0, adjustedHigh)))
                return (lower < upper ? lower : lower.nextDown, upper)
            }
            if padEdges, hi > lo {
                let padding = (hi - lo) * 0.02
                if (lo - padding).isFinite, (hi + padding).isFinite {
                    return Ticks.niceRange(min: lo - padding, max: hi + padding)
                }
            }
            return Ticks.niceRange(min: lo, max: hi)
        }
    }
}

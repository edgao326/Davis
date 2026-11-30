import DavisCore
import DavisNumerics
import Foundation

extension FigureLayout {
    static func resolveRange(
        axis: Axis, layer: Layer, horizontal: HorizontalAxis, data: DataProvider
    ) -> (Double, Double) {
        if !axis.autoRange { return (axis.min, axis.max) }
        var lo = Double.infinity
        var hi = -Double.infinity
        for s in layer.series where s.visible && s.xAxis == horizontal {
            switch s.kind {
            case .histogram:
                for b in HistogramGeometry.bins(for: s, data: data) {
                    includeValue(b.left, scale: axis.scale, lo: &lo, hi: &hi)
                    includeValue(b.right, scale: axis.scale, lo: &lo, hi: &hi)
                }
                continue
            case .box:
                if case .columns(_, _, _, _, _, let extra) = s.source {
                    includeValue(0.5, scale: axis.scale, lo: &lo, hi: &hi)
                    includeValue(Double(extra.count + 1) + 0.5, scale: axis.scale, lo: &lo, hi: &hi)
                }
                continue
            case .bars:
                // Horizontal bars map value onto X; include 0.
                for case let pt? in SeriesGeometry.extractXY(s, data: data) {
                    includeValue(0, scale: axis.scale, lo: &lo, hi: &hi)
                    includeValue(pt.y, scale: axis.scale, lo: &lo, hi: &hi)
                }
                continue
            case .columns:
                let pts = SeriesGeometry.extractXY(s, data: data).compactMap { $0 }
                let pad = SceneBuilder.minSpacing(pts.map(\.x)) * 0.6
                for pt in pts {
                    includeValue(pt.x - pad, scale: axis.scale, lo: &lo, hi: &hi)
                    includeValue(pt.x + pad, scale: axis.scale, lo: &lo, hi: &hi)
                }
                continue
            case .vectorsXYXY, .vectorsXYAM:
                includeVectorRange(s, horizontal: true, scale: axis.scale, data: data, lo: &lo, hi: &hi)
                continue
            default:
                break
            }

            switch s.source {
            case .columns(let tid, let xid, let yid, let xErrID, _, _):
                guard let table = data.table(tid) else { continue }
                let rowRange = s.rows ?? (0..<table.rowCount)
                let xVals = xid.flatMap { id in table.columns.first(where: { $0.id == id }) }
                let xErr = xErrID.flatMap { id in table.columns.first(where: { $0.id == id }) }
                let yCol = table.columns.first(where: { $0.id == yid })
                for r in rowRange where r >= 0 && r < table.rowCount {
                    if yCol?.masked.contains(r) == true { continue }
                    let xv = SeriesGeometry.numericValue(xVals, row: r) ?? Double(r + 1)
                    if !xv.isFinite { continue }
                    let e = abs(SeriesGeometry.numericValue(xErr, row: r) ?? 0)
                    includeValue(xv - e, scale: axis.scale, lo: &lo, hi: &hi)
                    includeValue(xv + e, scale: axis.scale, lo: &lo, hi: &hi)
                }
            case .function(let fn):
                for pt in FunctionSampler.sample(fn) {
                    includeValue(pt.x, scale: axis.scale, lo: &lo, hi: &hi)
                }
            case .matrix(let mid):
                if let m = data.matrix(mid) {
                    includeValue(m.xFrom, scale: axis.scale, lo: &lo, hi: &hi)
                    includeValue(m.xTo, scale: axis.scale, lo: &lo, hi: &hi)
                }
            }
        }
        return finalizeRange(lo: lo, hi: hi, axis: axis)
    }

    static func resolveRange(
        axis: Axis, layer: Layer, vertical: VerticalAxis, data: DataProvider
    ) -> (Double, Double) {
        if !axis.autoRange { return (axis.min, axis.max) }
        var lo = Double.infinity
        var hi = -Double.infinity
        for s in layer.series where s.visible && s.yAxis == vertical {
            switch s.kind {
            case .histogram:
                includeValue(0, scale: axis.scale, lo: &lo, hi: &hi)
                for b in HistogramGeometry.bins(for: s, data: data) {
                    includeValue(Double(b.count), scale: axis.scale, lo: &lo, hi: &hi)
                }
                continue
            case .box:
                if case .columns(let tid, _, let yid, _, _, let extra) = s.source,
                    let table = data.table(tid)
                {
                    let range = s.rows ?? (0..<table.rowCount)
                    for cid in [yid] + extra {
                        guard let col = table.columns.first(where: { $0.id == cid }) else { continue }
                        for r in range where r >= 0 && r < table.rowCount && !col.masked.contains(r) {
                            if let v = SeriesGeometry.numericValue(col, row: r) {
                                includeValue(v, scale: axis.scale, lo: &lo, hi: &hi)
                            }
                        }
                    }
                }
                continue
            case .columns:
                includeValue(0, scale: axis.scale, lo: &lo, hi: &hi)
            case .bars:
                let pts = SeriesGeometry.extractXY(s, data: data).compactMap { $0 }
                let pad = SceneBuilder.minSpacing(pts.map(\.x)) * 0.6
                for pt in pts {
                    includeValue(pt.x - pad, scale: axis.scale, lo: &lo, hi: &hi)
                    includeValue(pt.x + pad, scale: axis.scale, lo: &lo, hi: &hi)
                }
                continue
            case .vectorsXYXY, .vectorsXYAM:
                includeVectorRange(s, horizontal: false, scale: axis.scale, data: data, lo: &lo, hi: &hi)
                continue
            default:
                break
            }

            switch s.source {
            case .columns(let tid, _, let yid, _, let yErrID, _):
                guard let table = data.table(tid),
                    let yCol = table.columns.first(where: { $0.id == yid })
                else { continue }
                let rowRange = s.rows ?? (0..<table.rowCount)
                let yErr = yErrID.flatMap { id in table.columns.first(where: { $0.id == id }) }
                for r in rowRange where r >= 0 && r < table.rowCount {
                    if yCol.masked.contains(r) { continue }
                    guard let yv = SeriesGeometry.numericValue(yCol, row: r), yv.isFinite else { continue }
                    let e = abs(SeriesGeometry.numericValue(yErr, row: r) ?? 0)
                    includeValue(yv - e, scale: axis.scale, lo: &lo, hi: &hi)
                    includeValue(yv + e, scale: axis.scale, lo: &lo, hi: &hi)
                }
            case .matrix(let mid):
                if let m = data.matrix(mid) {
                    includeValue(m.yFrom, scale: axis.scale, lo: &lo, hi: &hi)
                    includeValue(m.yTo, scale: axis.scale, lo: &lo, hi: &hi)
                }
            case .function(let fn):
                for pt in FunctionSampler.sample(fn) {
                    includeValue(pt.y, scale: axis.scale, lo: &lo, hi: &hi)
                }
            }
        }
        return finalizeRange(lo: lo, hi: hi, axis: axis)
    }

    private static func includeVectorRange(
        _ s: Series, horizontal: Bool, scale: AxisScale, data: DataProvider,
        lo: inout Double, hi: inout Double
    ) {
        guard case .columns(let tid, let xid, let yid, _, _, let extra) = s.source,
            extra.count >= 2,
            let table = data.table(tid),
            let yCol = table.columns.first(where: { $0.id == yid }),
            let e1 = table.columns.first(where: { $0.id == extra[0] }),
            let e2 = table.columns.first(where: { $0.id == extra[1] })
        else { return }
        let xCol = xid.flatMap { id in table.columns.first(where: { $0.id == id }) }
        let range = s.rows ?? (0..<table.rowCount)
        let isAM = s.kind == .vectorsXYAM
        for r in range where r >= 0 && r < table.rowCount {
            guard let y1 = SeriesGeometry.numericValue(yCol, row: r),
                let v1 = SeriesGeometry.numericValue(e1, row: r),
                let v2 = SeriesGeometry.numericValue(e2, row: r)
            else { continue }
            let x1 = xCol.flatMap { SeriesGeometry.numericValue($0, row: r) } ?? Double(r + 1)
            let x2 = isAM ? x1 + v2 * cos(v1) : v1
            let y2 = isAM ? y1 + v2 * sin(v1) : v2
            if horizontal {
                includeValue(x1, scale: scale, lo: &lo, hi: &hi)
                includeValue(x2, scale: scale, lo: &lo, hi: &hi)
            } else {
                includeValue(y1, scale: scale, lo: &lo, hi: &hi)
                includeValue(y2, scale: scale, lo: &lo, hi: &hi)
            }
        }
    }

    private static func includeValue(
        _ value: Double, scale: AxisScale, lo: inout Double, hi: inout Double
    ) {
        guard value.isFinite else { return }
        if scale == .log10 && value <= 0 { return }
        if value < lo { lo = value }
        if value > hi { hi = value }
    }

    private static func finalizeRange(lo: Double, hi: Double, axis: Axis) -> (Double, Double) {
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
        return Ticks.niceRange(min: lo, max: hi)
    }
}

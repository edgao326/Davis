import CoreGraphics
import DavisCore
import Foundation

/// One resolved data point for an XY series.
public struct XYPoint: Equatable {
    public var row: Int
    public var x: Double
    public var y: Double
    public var xErr: Double?
    public var yErr: Double?

    public init(row: Int, x: Double, y: Double, xErr: Double? = nil, yErr: Double? = nil) {
        self.row = row
        self.x = x
        self.y = y
        self.xErr = xErr
        self.yErr = yErr
    }
}

/// Extracts XY points (preserving NaN/masked breaks as `nil`) and builds paths for
/// lines, splines, steps, drop lines, and error bars (part-3 M2).
public enum SeriesGeometry {
    public static func extractXY(_ series: Series, data: DataProvider) -> [XYPoint?] {
        switch series.source {
        case .columns(let tid, let xid, let yid, let xErrID, let yErrID, _):
            guard let table = data.table(tid),
                let yCol = table.columns.first(where: { $0.id == yid })
            else { return [] }
            let xCol = xid.flatMap { id in table.columns.first(where: { $0.id == id }) }
            guard xid == nil || xCol != nil else { return [] }
            let xErrCol = xErrID.flatMap { id in table.columns.first(where: { $0.id == id }) }
            let yErrCol = yErrID.flatMap { id in table.columns.first(where: { $0.id == id }) }
            let range = series.rows ?? (0..<table.rowCount)
            var result: [XYPoint?] = []
            result.reserveCapacity(range.count)
            for r in range where r >= 0 && r < table.rowCount {
                if yCol.masked.contains(r) || xCol?.masked.contains(r) == true {
                    result.append(nil)
                    continue
                }
                guard let y = numericValue(yCol, row: r), y.isFinite else {
                    result.append(nil)
                    continue
                }
                let x: Double
                if let xCol {
                    guard let xv = numericValue(xCol, row: r), xv.isFinite else {
                        result.append(nil)
                        continue
                    }
                    x = xv
                } else {
                    x = Double(r + 1)
                }
                let xe = errorValue(xErrCol, row: r)
                let ye = errorValue(yErrCol, row: r)
                result.append(XYPoint(row: r, x: x, y: y, xErr: xe, yErr: ye))
            }
            return result

        case .function(let fn):
            let samples = FunctionSampler.sample(fn)
            return samples.enumerated().map { idx, pt in
                guard pt.x.isFinite, pt.y.isFinite else { return nil }
                return XYPoint(row: idx, x: pt.x, y: pt.y, xErr: nil, yErr: nil)
            }

        case .matrix:
            return []
        }
    }

    private static func errorValue(_ col: Column?, row: Int) -> Double? {
        guard let col, !col.masked.contains(row),
            let value = numericValue(col, row: row), value.isFinite
        else { return nil }
        return abs(value)
    }

    public static func polylinePath(
        points: [XYPoint?], xMap: ScaleMap, yMap: ScaleMap, plotWidth: CGFloat
    ) -> ScenePath {
        var path = ScenePath()
        for run in contiguousPlotRuns(points, xMap: xMap, yMap: yMap) {
            let dec = Decimation.decimate(run, plotWidth: plotWidth)
            guard let first = dec.first else { continue }
            path.move(to: first)
            for p in dec.dropFirst() { path.line(to: p) }
        }
        return path
    }

    public static func stepsPath(
        points: [XYPoint?], xMap: ScaleMap, yMap: ScaleMap, verticalFirst: Bool
    ) -> ScenePath {
        var path = ScenePath()
        for run in contiguousPlotRuns(points, xMap: xMap, yMap: yMap) {
            guard let first = run.first else { continue }
            path.move(to: first)
            var prev = first
            for p in run.dropFirst() {
                if verticalFirst {
                    path.line(to: CGPoint(x: prev.x, y: p.y))
                } else {
                    path.line(to: CGPoint(x: p.x, y: prev.y))
                }
                path.line(to: p)
                prev = p
            }
        }
        return path
    }

    public static func dropLinesPath(
        points: [XYPoint?], xMap: ScaleMap, yMap: ScaleMap, plotRect: CGRect
    ) -> ScenePath {
        let baseY = yMap.toPlot(0).map { min(plotRect.maxY, max(plotRect.minY, $0)) } ?? plotRect.minY
        var path = ScenePath()
        for case let pt? in points {
            guard let px = xMap.toPlot(pt.x), let py = yMap.toPlot(pt.y) else { continue }
            path.move(to: CGPoint(x: px, y: baseY))
            path.line(to: CGPoint(x: px, y: py))
        }
        return path
    }

    /// Natural cubic spline (20 segments/interval) when x is strictly increasing;
    /// Catmull-Rom otherwise (part-3 M2).
    public static func splinePath(
        points: [XYPoint?], xMap: ScaleMap, yMap: ScaleMap
    ) -> ScenePath {
        var path = ScenePath()
        for run in contiguousPlotRuns(points, xMap: xMap, yMap: yMap) {
            guard run.count >= 2 else { continue }
            if run.count == 2 {
                path.move(to: run[0])
                path.line(to: run[1])
                continue
            }
            let strictlyIncreasing = zip(run, run.dropFirst()).allSatisfy { $0.x < $1.x - 1e-9 }
            let curve = strictlyIncreasing ? naturalCubicSpline(run) : catmullRomSpline(run)
            guard let first = curve.first else { continue }
            path.move(to: first)
            for p in curve.dropFirst() { path.line(to: p) }
        }
        return path
    }

    public static func errorBarsPath(
        points: [XYPoint?], style: ErrorBarStyle, xMap: ScaleMap, yMap: ScaleMap
    ) -> ScenePath {
        var path = ScenePath()
        let halfCap = CGFloat(style.cap) / 2
        for case let pt? in points {
            guard let cx = xMap.toPlot(pt.x), let cy = yMap.toPlot(pt.y) else { continue }
            if let ye = pt.yErr, ye > 0 {
                let lo = style.minus ? yMap.toPlot(pt.y - ye) : cy
                let hi = style.plus ? yMap.toPlot(pt.y + ye) : cy
                if let lo, let hi {
                    path.move(to: CGPoint(x: cx, y: lo))
                    path.line(to: CGPoint(x: cx, y: hi))
                    if halfCap > 0 {
                        if style.minus {
                            path.move(to: CGPoint(x: cx - halfCap, y: lo))
                            path.line(to: CGPoint(x: cx + halfCap, y: lo))
                        }
                        if style.plus {
                            path.move(to: CGPoint(x: cx - halfCap, y: hi))
                            path.line(to: CGPoint(x: cx + halfCap, y: hi))
                        }
                    }
                }
            }
            if let xe = pt.xErr, xe > 0 {
                let lo = style.minus ? xMap.toPlot(pt.x - xe) : cx
                let hi = style.plus ? xMap.toPlot(pt.x + xe) : cx
                if let lo, let hi {
                    path.move(to: CGPoint(x: lo, y: cy))
                    path.line(to: CGPoint(x: hi, y: cy))
                    if halfCap > 0 {
                        if style.minus {
                            path.move(to: CGPoint(x: lo, y: cy - halfCap))
                            path.line(to: CGPoint(x: lo, y: cy + halfCap))
                        }
                        if style.plus {
                            path.move(to: CGPoint(x: hi, y: cy - halfCap))
                            path.line(to: CGPoint(x: hi, y: cy + halfCap))
                        }
                    }
                }
            }
        }
        return path
    }

    private static func contiguousPlotRuns(
        _ points: [XYPoint?], xMap: ScaleMap, yMap: ScaleMap
    ) -> [[CGPoint]] {
        var runs: [[CGPoint]] = []
        var current: [CGPoint] = []
        for item in points {
            if let pt = item, let px = xMap.toPlot(pt.x), let py = yMap.toPlot(pt.y) {
                current.append(CGPoint(x: px, y: py))
            } else if !current.isEmpty {
                runs.append(current)
                current = []
            }
        }
        if !current.isEmpty { runs.append(current) }
        return runs
    }

    private static func naturalCubicSpline(_ pts: [CGPoint], segments: Int = 20) -> [CGPoint] {
        let n = pts.count
        let xs = pts.map { Double($0.x) }
        let ys = pts.map { Double($0.y) }
        var h = [Double](repeating: 0, count: n - 1)
        for i in 0..<(n - 1) { h[i] = xs[i + 1] - xs[i] }

        var alpha = [Double](repeating: 0, count: n)
        for i in 1..<(n - 1) {
            alpha[i] = (3 / h[i]) * (ys[i + 1] - ys[i]) - (3 / h[i - 1]) * (ys[i] - ys[i - 1])
        }
        var l = [Double](repeating: 1, count: n)
        var mu = [Double](repeating: 0, count: n)
        var z = [Double](repeating: 0, count: n)
        for i in 1..<(n - 1) {
            l[i] = 2 * (xs[i + 1] - xs[i - 1]) - h[i - 1] * mu[i - 1]
            mu[i] = h[i] / l[i]
            z[i] = (alpha[i] - h[i - 1] * z[i - 1]) / l[i]
        }
        var c = [Double](repeating: 0, count: n)
        var b = [Double](repeating: 0, count: n - 1)
        var d = [Double](repeating: 0, count: n - 1)
        for j in stride(from: n - 2, through: 0, by: -1) {
            c[j] = z[j] - mu[j] * c[j + 1]
            b[j] = (ys[j + 1] - ys[j]) / h[j] - h[j] * (c[j + 1] + 2 * c[j]) / 3
            d[j] = (c[j + 1] - c[j]) / (3 * h[j])
        }

        var out: [CGPoint] = []
        out.reserveCapacity((n - 1) * segments + 1)
        for i in 0..<(n - 1) {
            for s in 0..<segments {
                let dx = h[i] * Double(s) / Double(segments)
                let y = ys[i] + b[i] * dx + c[i] * dx * dx + d[i] * dx * dx * dx
                out.append(CGPoint(x: xs[i] + dx, y: y))
            }
        }
        out.append(pts[n - 1])
        return out
    }

    private static func catmullRomSpline(_ pts: [CGPoint], segments: Int = 20) -> [CGPoint] {
        let n = pts.count
        var out: [CGPoint] = []
        out.reserveCapacity((n - 1) * segments + 1)
        for i in 0..<(n - 1) {
            let p0 = pts[max(0, i - 1)]
            let p1 = pts[i]
            let p2 = pts[i + 1]
            let p3 = pts[min(n - 1, i + 2)]
            for s in 0..<segments {
                let t = CGFloat(s) / CGFloat(segments)
                let t2 = t * t
                let t3 = t2 * t
                let x = 0.5 * ((2 * p1.x) + (-p0.x + p2.x) * t
                    + (2 * p0.x - 5 * p1.x + 4 * p2.x - p3.x) * t2
                    + (-p0.x + 3 * p1.x - 3 * p2.x + p3.x) * t3)
                let y = 0.5 * ((2 * p1.y) + (-p0.y + p2.y) * t
                    + (2 * p0.y - 5 * p1.y + 4 * p2.y - p3.y) * t2
                    + (-p0.y + 3 * p1.y - 3 * p2.y + p3.y) * t3)
                out.append(CGPoint(x: x, y: y))
            }
        }
        out.append(pts[n - 1])
        return out
    }

    public static func numericValue(_ col: Column?, row: Int) -> Double? {
        guard let col else { return nil }
        switch col.values {
        case .number(let arr) where row < arr.count:
            return arr[row].isNaN ? nil : arr[row]
        case .date(let arr) where row < arr.count:
            return arr[row].isNaN ? nil : arr[row]
        default:
            return nil
        }
    }
}

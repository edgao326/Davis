import CoreGraphics
import DavisCore
import DavisNumerics
import Foundation

/// Five-number + mean + outlier statistics for one box plot column (part-3 M3).
public struct BoxStatistics: Equatable {
    public var p5: Double
    public var p25: Double
    public var median: Double
    public var p75: Double
    public var p95: Double
    public var mean: Double
    public var outliers: [Double]

    public static func compute(_ values: [Double]) -> BoxStatistics? {
        let usable = values.filter { $0.isFinite }
        guard !usable.isEmpty else { return nil }
        let s = Statistics.summary(usable)
        let p5 = Statistics.percentile(usable, 5)
        let p25 = Statistics.percentile(usable, 25)
        let p50 = Statistics.percentile(usable, 50)
        let p75 = Statistics.percentile(usable, 75)
        let p95 = Statistics.percentile(usable, 95)
        let outliers = usable.filter { $0 < p5 || $0 > p95 }
        return BoxStatistics(
            p5: p5, p25: p25, median: p50, p75: p75, p95: p95,
            mean: s.mean, outliers: outliers)
    }
}

/// Pie slice geometry (angles clockwise from 12 o'clock, summing to 2π).
public struct PieSlice: Equatable {
    public var row: Int
    public var label: String
    public var value: Double
    public var startAngle: Double
    public var sweepAngle: Double
}

public enum PieGeometry {
    public static func slices(for series: Series, data: DataProvider) -> [PieSlice] {
        guard case .columns(let tid, let xid, let yid, _, _, _) = series.source,
            let table = data.table(tid),
            let yCol = table.columns.first(where: { $0.id == yid })
        else { return [] }
        let xCol = xid.flatMap { id in table.columns.first(where: { $0.id == id }) }
        let range = series.rows ?? (0..<table.rowCount)
        var raw: [(row: Int, label: String, value: Double)] = []
        for r in range where r >= 0 && r < table.rowCount && !yCol.masked.contains(r) {
            if let v = SeriesGeometry.numericValue(yCol, row: r), v.isFinite, v > 0 {
                let lbl: String
                if let xCol {
                    switch xCol.values {
                    case .text(let arr) where r < arr.count && !arr[r].isEmpty: lbl = arr[r]
                    case .number(let arr) where r < arr.count && arr[r].isFinite: lbl = "\(arr[r])"
                    default: lbl = "\(r + 1)"
                    }
                } else {
                    lbl = "\(r + 1)"
                }
                raw.append((r, lbl, v))
            }
        }
        let total = raw.reduce(0.0) { $0 + $1.value }
        guard total > 0 else { return [] }

        var angle = Double.pi / 2.0  // 12 o'clock in CG coordinates
        return raw.map { entry in
            let sweep = 2.0 * Double.pi * (entry.value / total)
            let slice = PieSlice(
                row: entry.row, label: entry.label, value: entry.value,
                startAngle: angle, sweepAngle: sweep)
            angle -= sweep  // clockwise
            return slice
        }
    }
}

extension SceneBuilder {
    static func appendBoxSeries(
        _ series: Series, layerID: UUID, data: DataProvider,
        xMap: ScaleMap, yMap: ScaleMap, plot: CGRect, theme: FigureTheme,
        into items: inout [SceneItem]
    ) {
        guard case .columns(let tid, _, let yid, _, _, let extra) = series.source,
            let table = data.table(tid)
        else { return }
        let colIDs = [yid] + extra
        let range = series.rows ?? (0..<table.rowCount)
        let fillColor = (series.style.fill.visible ? series.style.fill.color : series.style.line.color)
            .withAlpha(series.style.fill.opacity)
        let strokeColor = series.style.line.color
        let stroke = StrokeStyle(color: strokeColor, width: series.style.line.width)

        for (colIndex, colID) in colIDs.enumerated() {
            guard let col = table.columns.first(where: { $0.id == colID }) else { continue }
            var vals: [Double] = []
            for r in range where r >= 0 && r < table.rowCount && !col.masked.contains(r) {
                if let v = SeriesGeometry.numericValue(col, row: r), v.isFinite { vals.append(v) }
            }
            guard let stats = BoxStatistics.compute(vals) else { continue }
            let xCenter = Double(colIndex + 1)
            guard let cx = xMap.toPlot(xCenter),
                let pxL = xMap.toPlot(xCenter - 0.25),
                let pxR = xMap.toPlot(xCenter + 0.25),
                let py5 = yMap.toPlot(stats.p5),
                let py25 = yMap.toPlot(stats.p25),
                let py50 = yMap.toPlot(stats.median),
                let py75 = yMap.toPlot(stats.p75),
                let py95 = yMap.toPlot(stats.p95),
                let pyMean = yMap.toPlot(stats.mean)
            else { continue }

            let halfW = max(4, abs(pxR - pxL) / 2)
            let capW = halfW * 0.6

            // Box (25–75)
            let boxRect = CGRect(
                x: cx - halfW, y: min(py25, py75),
                width: halfW * 2, height: abs(py75 - py25))
            items.append(
                SceneItem(
                    element: .series(layer: layerID, id: series.id),
                    shape: .path(.rect(boxRect)),
                    stroke: stroke, fill: fillColor, clip: plot))

            // Whiskers and caps
            var lines = ScenePath()
            lines.move(to: CGPoint(x: cx, y: py5))
            lines.line(to: CGPoint(x: cx, y: py25))
            lines.move(to: CGPoint(x: cx - capW, y: py5))
            lines.line(to: CGPoint(x: cx + capW, y: py5))
            lines.move(to: CGPoint(x: cx, y: py75))
            lines.line(to: CGPoint(x: cx, y: py95))
            lines.move(to: CGPoint(x: cx - capW, y: py95))
            lines.line(to: CGPoint(x: cx + capW, y: py95))
            items.append(
                SceneItem(
                    element: .series(layer: layerID, id: series.id),
                    shape: .path(lines),
                    stroke: StrokeStyle(color: strokeColor, width: min(series.style.line.width, theme.errorBarWidth)),
                    clip: plot))

            let median = ScenePath.line(from: CGPoint(x: cx - halfW, y: py50), to: CGPoint(x: cx + halfW, y: py50))
            items.append(
                SceneItem(
                    element: .series(layer: layerID, id: series.id),
                    shape: .path(median),
                    stroke: stroke, clip: plot))

            // Mean as a small square
            let meanPath = Symbols.path(for: .square, at: CGPoint(x: cx, y: pyMean), size: 4)
            items.append(
                SceneItem(
                    element: .series(layer: layerID, id: series.id),
                    shape: .path(meanPath),
                    fill: strokeColor, clip: plot))

            // Outliers as open circles
            for outVal in stats.outliers {
                guard let pyOut = yMap.toPlot(outVal) else { continue }
                let outPath = Symbols.path(for: .circle, at: CGPoint(x: cx, y: pyOut), size: 4)
                items.append(
                    SceneItem(
                        element: .series(layer: layerID, id: series.id),
                        shape: .path(outPath),
                        stroke: StrokeStyle(color: strokeColor, width: 0.75),
                        fill: theme.page, clip: plot))
            }
        }
    }

    static func appendVectorSeries(
        _ series: Series, isAngleMagnitude: Bool, layerID: UUID, data: DataProvider,
        xMap: ScaleMap, yMap: ScaleMap, plot: CGRect, into items: inout [SceneItem]
    ) {
        guard case .columns(let tid, let xid, let yid, _, _, let extra) = series.source,
            extra.count >= 2,
            let table = data.table(tid),
            let yCol = table.columns.first(where: { $0.id == yid }),
            let e1Col = table.columns.first(where: { $0.id == extra[0] }),
            let e2Col = table.columns.first(where: { $0.id == extra[1] })
        else { return }
        let xCol = xid.flatMap { id in table.columns.first(where: { $0.id == id }) }
        let range = series.rows ?? (0..<table.rowCount)

        var path = ScenePath()
        let headLen: CGFloat = 6
        let headAngle: CGFloat = 0.45

        for r in range where r >= 0 && r < table.rowCount {
            guard let y1 = SeriesGeometry.numericValue(yCol, row: r),
                let v1 = SeriesGeometry.numericValue(e1Col, row: r),
                let v2 = SeriesGeometry.numericValue(e2Col, row: r)
            else { continue }
            let x1 = xCol.flatMap { SeriesGeometry.numericValue($0, row: r) } ?? Double(r + 1)
            let x2: Double
            let y2: Double
            if isAngleMagnitude {
                x2 = x1 + v2 * cos(v1)
                y2 = y1 + v2 * sin(v1)
            } else {
                x2 = v1
                y2 = v2
            }
            guard let px1 = xMap.toPlot(x1), let py1 = yMap.toPlot(y1),
                let px2 = xMap.toPlot(x2), let py2 = yMap.toPlot(y2)
            else { continue }
            let start = CGPoint(x: px1, y: py1)
            let end = CGPoint(x: px2, y: py2)
            path.move(to: start)
            path.line(to: end)

            let dx = end.x - start.x
            let dy = end.y - start.y
            let len = hypot(dx, dy)
            if len > 1e-3 {
                let a = atan2(dy, dx)
                let w1 = CGPoint(
                    x: end.x - headLen * cos(a - headAngle),
                    y: end.y - headLen * sin(a - headAngle))
                let w2 = CGPoint(
                    x: end.x - headLen * cos(a + headAngle),
                    y: end.y - headLen * sin(a + headAngle))
                path.move(to: w1)
                path.line(to: end)
                path.line(to: w2)
            }
        }

        if !path.isEmpty {
            items.append(
                SceneItem(
                    element: .series(layer: layerID, id: series.id),
                    shape: .path(path),
                    stroke: StrokeStyle(
                        color: series.style.line.color, width: series.style.line.width,
                        lineJoin: .round, lineCap: .round),
                    clip: plot))
        }
    }

    static func appendPieSeries(
        _ series: Series, layerID: UUID, data: DataProvider,
        plot: CGRect, background: RGBA, theme: FigureTheme, into items: inout [SceneItem]
    ) {
        let slices = PieGeometry.slices(for: series, data: data)
        guard !slices.isEmpty else { return }
        let center = CGPoint(x: plot.midX, y: plot.midY)
        let radius = min(plot.width, plot.height) * 0.42

        for (idx, slice) in slices.enumerated() {
            let color = theme.color(at: idx)
            var path = ScenePath()
            path.move(to: center)
            let steps = max(8, Int(ceil(abs(slice.sweepAngle) / 0.08)))
            for s in 0...steps {
                let a = slice.startAngle - slice.sweepAngle * Double(s) / Double(steps)
                path.line(to: CGPoint(
                    x: center.x + radius * CGFloat(cos(a)),
                    y: center.y + radius * CGFloat(sin(a))))
            }
            path.close()
            items.append(
                SceneItem(
                    element: .point(layer: layerID, series: series.id, row: slice.row),
                    shape: .path(path),
                    stroke: StrokeStyle(color: background, width: theme.lineWidth, lineJoin: .miter),
                    fill: color,
                    clip: plot))
        }
    }
}

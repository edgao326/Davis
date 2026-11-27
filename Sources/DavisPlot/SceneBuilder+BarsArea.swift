import CoreGraphics
import DavisCore
import DavisNumerics
import Foundation

extension RGBA {
    func withAlpha(_ alpha: Double) -> RGBA {
        RGBA(red, green, blue, alpha)
    }
}

/// Resolved histogram bin geometry in data coordinates.
public struct HistogramBin: Equatable {
    public var left: Double
    public var right: Double
    public var count: Int
}

public enum HistogramGeometry {
    public static func bins(for series: Series, data: DataProvider) -> [HistogramBin] {
        guard case .columns(let tid, _, let yid, _, _, _) = series.source,
            let table = data.table(tid),
            let yCol = table.columns.first(where: { $0.id == yid })
        else { return [] }
        let range = series.rows ?? (0..<table.rowCount)
        var values: [Double] = []
        for r in range where r >= 0 && r < table.rowCount && !yCol.masked.contains(r) {
            if let v = SeriesGeometry.numericValue(yCol, row: r), v.isFinite {
                values.append(v)
            }
        }
        guard !values.isEmpty else { return [] }
        let opt = series.style.histogram
        let params: (begin: Double, end: Double, binSize: Double)
        if opt.automatic || opt.binSize <= 0 || opt.end <= opt.begin {
            params = Statistics.automaticBins(values)
        } else {
            params = (opt.begin, opt.end, opt.binSize)
        }
        let counts = Statistics.histogram(
            values, begin: params.begin, end: params.end, binSize: params.binSize)
        return counts.enumerated().map { idx, count in
            let left = params.begin + Double(idx) * params.binSize
            let right = min(params.end, left + params.binSize)
            return HistogramBin(left: left, right: right, count: count)
        }
    }
}

extension SceneBuilder {
    static func appendColumnsSeries(
        _ series: Series, groupIndex: Int, groupCount: Int,
        layerID: UUID, data: DataProvider, xMap: ScaleMap, yMap: ScaleMap,
        plot: CGRect, into items: inout [SceneItem]
    ) {
        let points = SeriesGeometry.extractXY(series, data: data).compactMap { $0 }
        guard !points.isEmpty else { return }

        let step = minSpacing(points.map(\.x))
        let gapFrac = min(0.8, max(0.0, series.style.bars.gapPercent / 100.0))
        let groupWidth = step * (1.0 - gapFrac)
        let barWidth = groupWidth / Double(max(1, groupCount))
        let offsetShift = (series.style.bars.offsetPercent / 100.0) * barWidth
        let baseY = yMap.toPlot(0).map { min(plot.maxY, max(plot.minY, $0)) } ?? plot.minY

        let fillColor = series.style.fill.visible ? series.style.fill.color : series.style.line.color
        let stroke = series.style.line.visible
            ? StrokeStyle(color: series.style.line.color, width: series.style.line.width)
            : nil

        for pt in points {
            let groupLeft = pt.x - groupWidth / 2
            let x0 = groupLeft + Double(groupIndex) * barWidth + offsetShift
            let x1 = x0 + barWidth
            guard let px0 = xMap.toPlot(x0), let px1 = xMap.toPlot(x1), let py = yMap.toPlot(pt.y)
            else { continue }
            let rect = CGRect(
                x: min(px0, px1), y: min(baseY, py),
                width: abs(px1 - px0), height: abs(py - baseY))
            items.append(
                SceneItem(
                    element: .point(layer: layerID, series: series.id, row: pt.row),
                    shape: .path(.rect(rect)),
                    stroke: stroke,
                    fill: fillColor,
                    clip: plot))
        }
    }

    static func appendHorizontalBarsSeries(
        _ series: Series, groupIndex: Int, groupCount: Int,
        layerID: UUID, data: DataProvider, xMap: ScaleMap, yMap: ScaleMap,
        plot: CGRect, into items: inout [SceneItem]
    ) {
        let points = SeriesGeometry.extractXY(series, data: data).compactMap { $0 }
        guard !points.isEmpty else { return }

        // For horizontal bars, category position is pt.x mapped onto yMap, value is pt.y mapped onto xMap.
        let step = minSpacing(points.map(\.x))
        let gapFrac = min(0.8, max(0.0, series.style.bars.gapPercent / 100.0))
        let groupHeight = step * (1.0 - gapFrac)
        let barHeight = groupHeight / Double(max(1, groupCount))
        let offsetShift = (series.style.bars.offsetPercent / 100.0) * barHeight
        let baseX = xMap.toPlot(0).map { min(plot.maxX, max(plot.minX, $0)) } ?? plot.minX

        let fillColor = series.style.fill.visible ? series.style.fill.color : series.style.line.color
        let stroke = series.style.line.visible
            ? StrokeStyle(color: series.style.line.color, width: series.style.line.width)
            : nil

        for pt in points {
            let groupBottom = pt.x - groupHeight / 2
            let y0 = groupBottom + Double(groupIndex) * barHeight + offsetShift
            let y1 = y0 + barHeight
            guard let py0 = yMap.toPlot(y0), let py1 = yMap.toPlot(y1), let px = xMap.toPlot(pt.y)
            else { continue }
            let rect = CGRect(
                x: min(baseX, px), y: min(py0, py1),
                width: abs(px - baseX), height: abs(py1 - py0))
            items.append(
                SceneItem(
                    element: .point(layer: layerID, series: series.id, row: pt.row),
                    shape: .path(.rect(rect)),
                    stroke: stroke,
                    fill: fillColor,
                    clip: plot))
        }
    }

    static func appendAreaSeries(
        _ series: Series, layerID: UUID, data: DataProvider,
        xMap: ScaleMap, yMap: ScaleMap, plot: CGRect, into items: inout [SceneItem]
    ) {
        let points = SeriesGeometry.extractXY(series, data: data)
        let lo = min(yMap.domainMin, yMap.domainMax)
        let hi = max(yMap.domainMin, yMap.domainMax)
        let baselineData = (lo <= 0 && hi >= 0) ? 0.0 : lo
        let baseY = yMap.toPlot(baselineData) ?? plot.minY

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

        let fillColor = (series.style.fill.visible ? series.style.fill.color : series.style.line.color)
            .withAlpha(series.style.fill.opacity)

        for run in runs where run.count >= 2 {
            var poly = ScenePath()
            poly.move(to: CGPoint(x: run[0].x, y: baseY))
            for p in run { poly.line(to: p) }
            poly.line(to: CGPoint(x: run[run.count - 1].x, y: baseY))
            poly.close()
            items.append(
                SceneItem(
                    element: .series(layer: layerID, id: series.id),
                    shape: .path(poly),
                    fill: fillColor,
                    clip: plot))

            if series.style.line.visible {
                var top = ScenePath()
                top.move(to: run[0])
                for p in run.dropFirst() { top.line(to: p) }
                items.append(
                    SceneItem(
                        element: .series(layer: layerID, id: series.id),
                        shape: .path(top),
                        stroke: StrokeStyle(
                            color: series.style.line.color, width: series.style.line.width,
                            dash: series.style.line.dash),
                        clip: plot))
            }
        }
    }

    static func appendHistogramSeries(
        _ series: Series, layerID: UUID, data: DataProvider,
        xMap: ScaleMap, yMap: ScaleMap, plot: CGRect, background: RGBA, theme: FigureTheme,
        into items: inout [SceneItem]
    ) {
        let bins = HistogramGeometry.bins(for: series, data: data)
        guard !bins.isEmpty else { return }
        let baseY = yMap.toPlot(0).map { min(plot.maxY, max(plot.minY, $0)) } ?? plot.minY
        let fillColor = (series.style.fill.visible ? series.style.fill.color : series.style.line.color)
            .withAlpha(series.style.fill.visible ? max(0.35, series.style.fill.opacity) : 0.75)
        let stroke = if theme == .modern && !series.style.line.visible {
            StrokeStyle(color: background, width: theme.histogramEdgeWidth)
        } else {
            StrokeStyle(color: series.style.line.color, width: max(0.5, series.style.line.width))
        }

        for (idx, bin) in bins.enumerated() {
            guard let px0 = xMap.toPlot(bin.left), let px1 = xMap.toPlot(bin.right),
                let py = yMap.toPlot(Double(bin.count))
            else { continue }
            let rect = CGRect(
                x: min(px0, px1), y: min(baseY, py),
                width: abs(px1 - px0), height: abs(py - baseY))
            items.append(
                SceneItem(
                    element: .point(layer: layerID, series: series.id, row: idx),
                    shape: .path(.rect(rect)),
                    stroke: stroke,
                    fill: fillColor,
                    clip: plot))
        }
    }

    static func minSpacing(_ xs: [Double]) -> Double {
        let sorted = xs.sorted()
        guard sorted.count >= 2 else { return 1.0 }
        var best = Double.infinity
        for i in 1..<sorted.count {
            let d = sorted[i] - sorted[i - 1]
            if d > 1e-9 && d < best { best = d }
        }
        return best.isFinite ? best : 1.0
    }
}

import CoreGraphics
import DavisCore
import Foundation

extension SceneBuilder {
    static func appendSeries(
        layer: Layer, layout: LayerLayout, figure: Figure, data: DataProvider, theme: FigureTheme,
        into items: inout [SceneItem]
    ) {
        let plot = layout.plotRect
        let colSeriesBottom = layer.series.filter { $0.visible && $0.kind == .columns && $0.xAxis == .bottom }
        let colSeriesTop = layer.series.filter { $0.visible && $0.kind == .columns && $0.xAxis == .top }
        let barSeriesLeft = layer.series.filter { $0.visible && $0.kind == .bars && $0.yAxis == .left }
        let barSeriesRight = layer.series.filter { $0.visible && $0.kind == .bars && $0.yAxis == .right }

        for series in layer.series where series.visible {
            let xMap = series.xAxis == .bottom ? layout.bottomMap : layout.topMap
            let yMap = series.yAxis == .left ? layout.leftMap : layout.rightMap

            switch series.kind {
            case .line, .scatter, .lineSymbol, .spline, .stepsVertical, .stepsHorizontal, .dropLines:
                appendXYSeries(
                    series, layerID: layer.id, data: data, xMap: xMap, yMap: yMap,
                    plot: plot, into: &items)
            case .columns:
                let group = series.xAxis == .bottom ? colSeriesBottom : colSeriesTop
                let idx = group.firstIndex(where: { $0.id == series.id }) ?? 0
                appendColumnsSeries(
                    series, groupIndex: idx, groupCount: group.count,
                    layerID: layer.id, data: data, xMap: xMap, yMap: yMap, plot: plot, into: &items)
            case .bars:
                let group = series.yAxis == .left ? barSeriesLeft : barSeriesRight
                let idx = group.firstIndex(where: { $0.id == series.id }) ?? 0
                appendHorizontalBarsSeries(
                    series, groupIndex: idx, groupCount: group.count,
                    layerID: layer.id, data: data, xMap: xMap, yMap: yMap, plot: plot, into: &items)
            case .area:
                appendAreaSeries(
                    series, layerID: layer.id, data: data, xMap: xMap, yMap: yMap, plot: plot, into: &items)
            case .histogram:
                appendHistogramSeries(
                    series, layerID: layer.id, data: data, xMap: xMap, yMap: yMap, plot: plot, into: &items)
            case .box:
                appendBoxSeries(
                    series, layerID: layer.id, data: data, xMap: xMap, yMap: yMap,
                    plot: plot, theme: theme, into: &items)
            case .vectorsXYXY:
                appendVectorSeries(
                    series, isAngleMagnitude: false, layerID: layer.id, data: data,
                    xMap: xMap, yMap: yMap, plot: plot, into: &items)
            case .vectorsXYAM:
                appendVectorSeries(
                    series, isAngleMagnitude: true, layerID: layer.id, data: data,
                    xMap: xMap, yMap: yMap, plot: plot, into: &items)
            case .pie:
                appendPieSeries(
                    series, layerID: layer.id, data: data, plot: plot, theme: theme, into: &items)
            case .heatmap, .grayscale, .contour, .contourFilled:
                appendMatrixSeries(
                    series, layerID: layer.id, figure: figure, data: data,
                    xMap: xMap, yMap: yMap, plot: plot, theme: theme, into: &items)
            }
        }
    }

    private static func appendXYSeries(
        _ series: Series, layerID: UUID, data: DataProvider,
        xMap: ScaleMap, yMap: ScaleMap, plot: CGRect, into items: inout [SceneItem]
    ) {
        let points = SeriesGeometry.extractXY(series, data: data)
        guard !points.isEmpty else { return }

        // 1. Error bars behind symbols/lines.
        let errPath = SeriesGeometry.errorBarsPath(
            points: points, style: series.style.errorBars, xMap: xMap, yMap: yMap)
        if !errPath.isEmpty {
            let errColor = series.style.errorBars.color
                ?? (series.style.symbol.visible ? series.style.symbol.fill : series.style.line.color)
            items.append(
                SceneItem(
                    element: .series(layer: layerID, id: series.id),
                    shape: .path(errPath),
                    stroke: StrokeStyle(
                        color: errColor, width: series.style.errorBars.width,
                        lineJoin: .miter, lineCap: .butt),
                    clip: plot))
        }

        // 2. Line / spline / steps / dropLines.
        let drawLine: Bool
        switch series.kind {
        case .scatter: drawLine = false
        default: drawLine = series.style.line.visible
        }
        if drawLine {
            let path: ScenePath
            switch series.kind {
            case .spline:
                path = SeriesGeometry.splinePath(points: points, xMap: xMap, yMap: yMap)
            case .stepsVertical:
                path = SeriesGeometry.stepsPath(points: points, xMap: xMap, yMap: yMap, verticalFirst: true)
            case .stepsHorizontal:
                path = SeriesGeometry.stepsPath(points: points, xMap: xMap, yMap: yMap, verticalFirst: false)
            case .dropLines:
                path = SeriesGeometry.dropLinesPath(points: points, xMap: xMap, yMap: yMap, plotRect: plot)
            default:
                path = SeriesGeometry.polylinePath(
                    points: points, xMap: xMap, yMap: yMap, plotWidth: plot.width)
            }
            if !path.isEmpty {
                items.append(
                    SceneItem(
                        element: .series(layer: layerID, id: series.id),
                        shape: .path(path),
                        stroke: StrokeStyle(
                            color: series.style.line.color,
                            width: series.style.line.width,
                            dash: series.style.line.dash,
                            lineJoin: .round, lineCap: .round),
                        clip: plot))
            }
        }

        // 3. Symbols (each point individually hit-testable as `.point(layer, series, row)`).
        let drawSymbols = (series.kind == .scatter || series.kind == .lineSymbol)
            && series.style.symbol.visible && series.style.symbol.shape != .none
        if drawSymbols {
            let sym = series.style.symbol
            let strokeOnly = Symbols.isStrokeOnly(sym.shape)
            let symSize = CGFloat(sym.size)
            for case let pt? in points {
                guard let px = xMap.toPlot(pt.x), let py = yMap.toPlot(pt.y) else { continue }
                let symPath = Symbols.path(for: sym.shape, at: CGPoint(x: px, y: py), size: symSize)
                let fill: RGBA? = strokeOnly ? nil : sym.fill
                let stroke: StrokeStyle?
                if strokeOnly {
                    stroke = StrokeStyle(
                        color: sym.fill, width: max(1.0, sym.edgeWidth),
                        lineJoin: .round, lineCap: .round)
                } else if sym.edgeWidth > 0 {
                    stroke = StrokeStyle(
                        color: sym.edge, width: sym.edgeWidth,
                        lineJoin: .round, lineCap: .round)
                } else {
                    stroke = nil
                }
                items.append(
                    SceneItem(
                        element: .point(layer: layerID, series: series.id, row: pt.row),
                        shape: .path(symPath),
                        stroke: stroke,
                        fill: fill,
                        clip: plot))
            }
        }
    }
}

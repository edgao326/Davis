import CoreGraphics
import DavisCore
import DavisNumerics
import Foundation

extension SceneBuilder {
    private static let contourLevelLimit = 256

    static func appendMatrixSeries(
        _ series: Series, layerID: UUID, figure: Figure, data: DataProvider,
        xMap: ScaleMap, yMap: ScaleMap, plot: CGRect, theme: FigureTheme,
        into items: inout [SceneItem]
    ) {
        guard case .matrix(let mid) = series.source, let matrix = data.matrix(mid) else { return }
        let mapName = series.kind == .grayscale ? "gray" : series.style.colorMap.name
        let zMinOverride = series.style.colorMap.min
        let zMaxOverride = series.style.colorMap.max

        guard let px0 = xMap.toPlot(matrix.xFrom),
            let px1 = xMap.toPlot(matrix.xTo),
            let py0 = yMap.toPlot(matrix.yFrom),
            let py1 = yMap.toPlot(matrix.yTo)
        else { return }
        let imgRect = CGRect(
            x: min(px0, px1), y: min(py0, py1),
            width: abs(px1 - px0), height: abs(py1 - py0))

        var zRange: (Double, Double)?
        switch series.kind {
        case .heatmap, .grayscale:
            if let built = ColorMaps.image(
                for: matrix, mapName: mapName,
                minOverride: zMinOverride, maxOverride: zMaxOverride)
            {
                items.append(
                    SceneItem(
                        element: .series(layer: layerID, id: series.id),
                        shape: .image(built.image, imgRect),
                        clip: plot))
                zRange = (built.min, built.max)
            }

        case .contourFilled:
            let levelCount = min(contourLevelLimit, max(1, series.style.contour.levels))
            if let built = ColorMaps.image(
                for: matrix, mapName: mapName,
                minOverride: zMinOverride, maxOverride: zMaxOverride,
                quantizedLevels: levelCount)
            {
                items.append(
                    SceneItem(
                        element: .series(layer: layerID, id: series.id),
                        shape: .image(built.image, imgRect),
                        clip: plot))
                zRange = (built.min, built.max)
                appendContours(
                    matrix: matrix, series: series, layerID: layerID,
                    zMin: built.min, zMax: built.max,
                    xMap: xMap, yMap: yMap, plot: plot, theme: theme, into: &items)
            }

        case .contour:
            let finite = matrix.values.filter(\.isFinite)
            let zMin = zMinOverride ?? finite.min() ?? 0
            let zMax = zMaxOverride ?? finite.max() ?? 1
            appendContours(
                matrix: matrix, series: series, layerID: layerID,
                zMin: zMin, zMax: zMax,
                xMap: xMap, yMap: yMap, plot: plot, theme: theme, into: &items)

        default:
            break
        }

        if let (zMin, zMax) = zRange {
            appendColorBar(
                series: series, layerID: layerID, figure: figure, plot: plot,
                mapName: mapName, zMin: zMin, zMax: zMax, theme: theme, into: &items)
        }
    }

    public static func contourLevels(min zMin: Double, max zMax: Double, count: Int) -> [Double] {
        guard count > 0, zMin.isFinite, zMax.isFinite, zMax > zMin else { return [] }
        let count = min(count, contourLevelLimit)
        let span = zMax - zMin
        return (1...count).map { k in
            let fraction = Double(k) / Double(count + 1)
            return span.isFinite ? zMin + fraction * span : (1 - fraction) * zMin + fraction * zMax
        }
    }

    private static func appendContours(
        matrix: Matrix, series: Series, layerID: UUID,
        zMin: Double, zMax: Double,
        xMap: ScaleMap, yMap: ScaleMap, plot: CGRect, theme: FigureTheme,
        into items: inout [SceneItem]
    ) {
        let levels = contourLevels(min: zMin, max: zMax, count: max(1, series.style.contour.levels))
        guard !levels.isEmpty, matrix.rows > 1, matrix.columns > 1 else { return }

        let colDenom = Double(matrix.columns - 1)
        let rowDenom = Double(matrix.rows - 1)
        let lineColor = series.style.contour.lineColor ?? theme.ink
        let width = max(0.5, series.style.line.width * 0.75)

        var path = ScenePath()
        for level in levels {
            let polylines = Contours.lines(
                values: matrix.values, rows: matrix.rows, columns: matrix.columns, level: level)
            for poly in polylines where poly.count >= 2 {
                var started = false
                for pt in poly {
                    let x = matrix.xFrom + (pt.x / colDenom) * (matrix.xTo - matrix.xFrom)
                    let y = matrix.yFrom + (pt.y / rowDenom) * (matrix.yTo - matrix.yFrom)
                    guard let px = xMap.toPlot(x), let py = yMap.toPlot(y) else { continue }
                    let p = CGPoint(x: px, y: py)
                    if !started {
                        path.move(to: p)
                        started = true
                    } else {
                        path.line(to: p)
                    }
                }
            }
        }
        if !path.isEmpty {
            items.append(
                SceneItem(
                    element: .series(layer: layerID, id: series.id),
                    shape: .path(path),
                    stroke: StrokeStyle(color: lineColor, width: width, lineJoin: .round, lineCap: .round),
                    clip: plot))
        }
    }

    private static func appendColorBar(
        series: Series, layerID: UUID, figure: Figure, plot: CGRect,
        mapName: String, zMin: Double, zMax: Double, theme: FigureTheme,
        into items: inout [SceneItem]
    ) {
        guard let barImg = ColorMaps.colorBarImage(mapName: mapName) else { return }
        let barW: CGFloat = 10
        let gap: CGFloat = 10
        let barRect = CGRect(x: plot.maxX + gap, y: plot.minY, width: barW, height: plot.height)
        items.append(
            SceneItem(
                element: .colorBar(layer: layerID, series: series.id),
                shape: .image(barImg, barRect)))
        items.append(
            SceneItem(
                element: .colorBar(layer: layerID, series: series.id),
                shape: .path(.rect(barRect)),
                stroke: StrokeStyle(color: theme.ink, width: 0.5)))

        let tickAxis = Axis()
        let resolved = AxisTicks.resolve(
            axis: tickAxis, min: zMin, max: zMax,
            fontSize: max(7, figure.baseFontSize - 1), fontFamily: figure.fontFamily, allowsOffset: false)
        let zMap = ScaleMap(
            domainMin: zMin, domainMax: zMax, rangeMin: barRect.minY, rangeMax: barRect.maxY)
        var ticksPath = ScenePath()
        for val in resolved.major {
            guard val >= zMin - 1e-9, val <= zMax + 1e-9, let py = zMap.toPlot(val) else { continue }
            ticksPath.move(to: CGPoint(x: barRect.maxX, y: py))
            ticksPath.line(to: CGPoint(x: barRect.maxX + 3, y: py))
        }
        let alignment = TextAlignment(horizontal: .leading, vertical: .middle)
        for (py, label) in resolved.labelsThatFit(map: zMap, horizontal: false, alignment: alignment, angle: 0, include: {
            $0 >= zMin - 1e-9 && $0 <= zMax + 1e-9
        }) {
            items.append(
                SceneItem(
                    element: .colorBar(layer: layerID, series: series.id),
                    shape: .text(
                        label,
                        anchor: CGPoint(x: barRect.maxX + 5, y: py),
                        alignment: alignment, angle: 0)))
        }
        if !ticksPath.isEmpty {
            items.append(
                SceneItem(
                    element: .colorBar(layer: layerID, series: series.id),
                    shape: .path(ticksPath),
                    stroke: StrokeStyle(color: theme.ink, width: 0.5)))
        }
    }
}

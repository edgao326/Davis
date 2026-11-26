import AppKit
import CoreGraphics
import DavisCore
import DavisPlot
import Foundation

/// Data Reader tool: snaps to the nearest data point within 8 pt, displays x/y/row read-out,
/// and steps along the series with left/right arrow keys (UI §8.3).
public final class DataReaderTool: CanvasTool {
    public struct Sample: Equatable {
        public var layerID: UUID
        public var seriesID: UUID
        public var row: Int
        public var dataX: Double
        public var dataY: Double
        public var plotPoint: CGPoint
    }

    public weak var context: CanvasToolContext?
    public private(set) var current: Sample?

    public init(context: CanvasToolContext? = nil) {
        self.context = context
    }

    public var hint: String {
        if let s = current {
            return String(format: "Row %d · x = %.6g · y = %.6g", s.row + 1, s.dataX, s.dataY)
        }
        return String(localized: "Click or move near a point · Arrow keys step along the series")
    }

    public var cursor: NSCursor { .crosshair }

    public func mouseDown(_ e: CanvasEvent) {
        snap(to: e.point, radius: 8)
    }

    public func mouseDragged(_ e: CanvasEvent) {
        snap(to: e.point, radius: 12)
    }

    public func mouseUp(_ e: CanvasEvent) {}

    public func mouseMoved(_ e: CanvasEvent) {
        snap(to: e.point, radius: 8)
    }

    public func keyDown(_ key: CanvasKey) -> Bool {
        guard let cur = current, let ctx = context, let figure = ctx.figure,
            let layer = figure.layers.first(where: { $0.id == cur.layerID }),
            let series = layer.series.first(where: { $0.id == cur.seriesID }),
            let geom = ctx.scene.layers.first(where: { $0.layerID == cur.layerID })
        else { return false }

        let step: Int
        switch key {
        case .leftArrow: step = -1
        case .rightArrow: step = 1
        default: return false
        }

        let pts = SeriesGeometry.extractXY(series, data: ctx.projectState).compactMap { $0 }
        guard let idx = pts.firstIndex(where: { $0.row == cur.row }) else { return false }
        let nextIdx = min(pts.count - 1, max(0, idx + step))
        let pt = pts[nextIdx]
        let xMap = series.xAxis == .bottom ? geom.bottomMap : geom.topMap
        let yMap = series.yAxis == .left ? geom.leftMap : geom.rightMap
        guard let px = xMap.toPlot(pt.x), let py = yMap.toPlot(pt.y) else { return false }

        current = Sample(
            layerID: cur.layerID, seriesID: cur.seriesID, row: pt.row,
            dataX: pt.x, dataY: pt.y, plotPoint: CGPoint(x: px, y: py))
        ctx.setStatusHint(hint)
        ctx.invalidateOverlay()
        return true
    }

    public func snap(to point: CGPoint, radius: CGFloat) {
        guard let ctx = context, let figure = ctx.figure else { return }
        var bestDist = radius
        var best: Sample?

        for layer in figure.layers {
            guard let geom = ctx.scene.layers.first(where: { $0.layerID == layer.id }) else { continue }
            for series in layer.series where series.visible {
                let xMap = series.xAxis == .bottom ? geom.bottomMap : geom.topMap
                let yMap = series.yAxis == .left ? geom.leftMap : geom.rightMap
                for case let pt? in SeriesGeometry.extractXY(series, data: ctx.projectState) {
                    guard let px = xMap.toPlot(pt.x), let py = yMap.toPlot(pt.y) else { continue }
                    let d = hypot(px - point.x, py - point.y)
                    if d <= bestDist {
                        bestDist = d
                        best = Sample(
                            layerID: layer.id, seriesID: series.id, row: pt.row,
                            dataX: pt.x, dataY: pt.y, plotPoint: CGPoint(x: px, y: py))
                    }
                }
            }
        }
        if let best {
            current = best
            ctx.setStatusHint(hint)
            ctx.invalidateOverlay()
        }
    }

    public func overlay() -> [SceneItem] {
        guard let s = current, let ctx = context,
            let geom = ctx.scene.layers.first(where: { $0.layerID == s.layerID })
        else { return [] }
        let accent = RGBA(0.0, 0.45, 0.95, 0.85)
        var cross = ScenePath()
        cross.move(to: CGPoint(x: geom.plotRect.minX, y: s.plotPoint.y))
        cross.line(to: CGPoint(x: geom.plotRect.maxX, y: s.plotPoint.y))
        cross.move(to: CGPoint(x: s.plotPoint.x, y: geom.plotRect.minY))
        cross.line(to: CGPoint(x: s.plotPoint.x, y: geom.plotRect.maxY))

        let marker = Symbols.path(for: .circle, at: s.plotPoint, size: 8)
        let text = String(format: "(%.4g, %.4g) #%d", s.dataX, s.dataY, s.row + 1)
        let block = LabelMarkup.parse(text, fontSize: 9, color: .white)
        let m = TextMeasurer.measure(block)
        let pill = CGRect(
            x: min(geom.plotRect.maxX - m.width - 10, s.plotPoint.x + 8),
            y: min(geom.plotRect.maxY - m.height - 8, s.plotPoint.y + 8),
            width: m.width + 8, height: m.height + 6)

        return [
            SceneItem(
                element: .figure, shape: .path(cross),
                stroke: StrokeStyle(color: accent, width: 0.75, dash: .dashed),
                clip: geom.plotRect),
            SceneItem(
                element: .figure, shape: .path(marker),
                stroke: StrokeStyle(color: accent, width: 1.5), fill: .white,
                clip: geom.plotRect),
            SceneItem(element: .figure, shape: .path(.rect(pill)), fill: RGBA(0.1, 0.1, 0.1, 0.85)),
            SceneItem(
                element: .figure,
                shape: .text(
                    block, anchor: CGPoint(x: pill.minX + 4, y: pill.midY),
                    alignment: TextAlignment(horizontal: .leading, vertical: .middle), angle: 0)),
        ]
    }
}

/// Range tool: places two vertical X markers stored per figure in WorkspaceModel (UI §8.3).
public final class RangeTool: CanvasTool {
    public weak var context: CanvasToolContext?
    private var draggingStartX: Double?
    private var activeLayerID: UUID?

    public init(context: CanvasToolContext? = nil) {
        self.context = context
    }

    public var hint: String {
        if let r = context?.dataRange {
            return String(format: "Range: %.5g to %.5g", r.minX, r.maxX)
        }
        return String(localized: "Drag across the plot to select an X range for analysis")
    }

    public var cursor: NSCursor { .resizeLeftRight }

    public func mouseDown(_ e: CanvasEvent) {
        guard let ctx = context,
            let geom = ctx.scene.layers.first(where: { $0.plotRect.contains(e.point) })
        else { return }
        let x = geom.bottomMap.toData(e.point.x)
        activeLayerID = geom.layerID
        draggingStartX = x
        ctx.dataRange = FigureDataRange(layerID: geom.layerID, minX: x, maxX: x)
        ctx.setStatusHint(hint)
        ctx.invalidateOverlay()
    }

    public func mouseDragged(_ e: CanvasEvent) {
        guard let ctx = context, let lid = activeLayerID, let startX = draggingStartX,
            let geom = ctx.scene.layers.first(where: { $0.layerID == lid })
        else { return }
        let x = geom.bottomMap.toData(e.point.x)
        ctx.dataRange = FigureDataRange(layerID: lid, minX: startX, maxX: x)
        ctx.setStatusHint(hint)
        ctx.invalidateOverlay()
    }

    public func mouseUp(_ e: CanvasEvent) {
        draggingStartX = nil
    }

    public func mouseMoved(_ e: CanvasEvent) {}

    public func keyDown(_ key: CanvasKey) -> Bool {
        if key == .escape || key == .delete {
            context?.dataRange = nil
            context?.setStatusHint(hint)
            context?.invalidateOverlay()
            return true
        }
        return false
    }

    public func overlay() -> [SceneItem] {
        guard let ctx = context, let r = ctx.dataRange,
            let geom = ctx.scene.layers.first(where: { $0.layerID == r.layerID }),
            let px0 = geom.bottomMap.toPlot(r.minX),
            let px1 = geom.bottomMap.toPlot(r.maxX)
        else { return [] }
        let accent = RGBA(0.0, 0.45, 0.95, 0.9)
        let band = CGRect(
            x: min(px0, px1), y: geom.plotRect.minY,
            width: abs(px1 - px0), height: geom.plotRect.height)
        var lines = ScenePath()
        lines.move(to: CGPoint(x: px0, y: geom.plotRect.minY))
        lines.line(to: CGPoint(x: px0, y: geom.plotRect.maxY))
        lines.move(to: CGPoint(x: px1, y: geom.plotRect.minY))
        lines.line(to: CGPoint(x: px1, y: geom.plotRect.maxY))
        return [
            SceneItem(
                element: .figure, shape: .path(.rect(band)),
                fill: RGBA(0.0, 0.45, 0.95, 0.1), clip: geom.plotRect),
            SceneItem(
                element: .figure, shape: .path(lines),
                stroke: StrokeStyle(color: accent, width: 1.25), clip: geom.plotRect),
        ]
    }
}

import AppKit
import CoreGraphics
import DavisCore
import DavisPlot
import Foundation

private func navigationAxes(_ layer: Layer, _ geometry: LayerGeometry) -> [(AxisPosition, ScaleMap)] {
    var axes: [(AxisPosition, ScaleMap)] = [(.bottom, geometry.bottomMap), (.left, geometry.leftMap)]
    if layer.top.visible || layer.series.contains(where: { $0.visible && $0.xAxis == .top }) {
        axes.append((.top, geometry.topMap))
    }
    if layer.right.visible || layer.series.contains(where: { $0.visible && $0.yAxis == .right }) {
        axes.append((.right, geometry.rightMap))
    }
    return axes
}

/// Zoom tool: drag a rubber-band rectangle inside a layer to zoom its axes (UI §8.3).
public final class ZoomTool: CanvasTool {
    public weak var context: CanvasToolContext?
    private var startPoint: CGPoint?
    private var currentPoint: CGPoint?
    private var activeLayerID: UUID?

    public init(context: CanvasToolContext? = nil) {
        self.context = context
    }

    public var hint: String {
        String(localized: "Drag a rectangle to zoom in · Shift-Cmd-R to rescale")
    }

    public var cursor: NSCursor { .crosshair }

    public func mouseDown(_ e: CanvasEvent) {
        guard let ctx = context,
            let geom = ctx.scene.layers.first(where: { $0.plotRect.contains(e.point) })
        else { return }
        activeLayerID = geom.layerID
        startPoint = e.point
        currentPoint = e.point
        ctx.invalidateOverlay()
    }

    public func mouseDragged(_ e: CanvasEvent) {
        guard startPoint != nil else { return }
        currentPoint = e.point
        context?.invalidateOverlay()
    }

    public func mouseUp(_ e: CanvasEvent) {
        defer {
            startPoint = nil
            currentPoint = nil
            activeLayerID = nil
            context?.invalidateOverlay()
        }
        guard let ctx = context, let start = startPoint, let lid = activeLayerID,
            let geom = ctx.scene.layers.first(where: { $0.layerID == lid }),
            let layer = ctx.figure?.layers.first(where: { $0.id == lid })
        else { return }
        let rect = CGRect(
            x: min(start.x, e.point.x), y: min(start.y, e.point.y),
            width: abs(e.point.x - start.x), height: abs(e.point.y - start.y))
        guard rect.width >= 4, rect.height >= 4 else { return }

        ctx.performEdit(String(localized: "Zoom"), coalesceKey: nil) { state in
            for (edge, map) in navigationAxes(layer, geom) {
                let horizontal = edge == .bottom || edge == .top
                let first = map.toData(horizontal ? rect.minX : rect.minY)
                let last = map.toData(horizontal ? rect.maxX : rect.maxY)
                try state.updateAxis(figure: ctx.figureID, layer: lid, edge: edge) {
                    $0.autoRange = false
                    $0.min = min(first, last)
                    $0.max = max(first, last)
                }
            }
        }
    }

    public func mouseMoved(_ e: CanvasEvent) {}

    public func keyDown(_ key: CanvasKey) -> Bool {
        if key == .escape, startPoint != nil {
            startPoint = nil
            currentPoint = nil
            activeLayerID = nil
            context?.invalidateOverlay()
            return true
        }
        return false
    }

    public func overlay() -> [SceneItem] {
        guard let start = startPoint, let cur = currentPoint else { return [] }
        let rect = CGRect(
            x: min(start.x, cur.x), y: min(start.y, cur.y),
            width: abs(cur.x - start.x), height: abs(cur.y - start.y))
        return [
            SceneItem(
                element: .figure,
                shape: .path(.rect(rect)),
                stroke: StrokeStyle(color: RGBA(0.0, 0.45, 0.95, 0.9), width: 1.0, dash: .dashed),
                fill: RGBA(0.0, 0.45, 0.95, 0.1))
        ]
    }
}

/// Pan tool: drag inside a layer to pan both horizontal and vertical axes (UI §8.3).
public final class PanTool: CanvasTool {
    public weak var context: CanvasToolContext?
    private var activeLayerID: UUID?
    private var startMouse: CGPoint?
    private var initialAxes: [(AxisPosition, ScaleMap)] = []
    private var coalesceKey = ""

    public init(context: CanvasToolContext? = nil) {
        self.context = context
    }

    public var hint: String {
        String(localized: "Drag to pan axes · Shift-Cmd-R to rescale")
    }

    public var cursor: NSCursor { .openHand }

    public func mouseDown(_ e: CanvasEvent) {
        guard let ctx = context,
            let geom = ctx.scene.layers.first(where: { $0.plotRect.contains(e.point) }),
            let layer = ctx.figure?.layers.first(where: { $0.id == geom.layerID })
        else { return }
        activeLayerID = geom.layerID
        startMouse = e.point
        initialAxes = navigationAxes(layer, geom)
        coalesceKey = "pan-\(UUID().uuidString)"
    }

    public func mouseDragged(_ e: CanvasEvent) {
        guard let ctx = context, let lid = activeLayerID, let start = startMouse else { return }
        ctx.performEdit(String(localized: "Pan"), coalesceKey: coalesceKey) { state in
            for (edge, map) in initialAxes {
                let horizontal = edge == .bottom || edge == .top
                let delta = horizontal ? e.point.x - start.x : e.point.y - start.y
                let first = map.toData(map.rangeMin - delta)
                let last = map.toData(map.rangeMax - delta)
                try state.updateAxis(figure: ctx.figureID, layer: lid, edge: edge) {
                    $0.autoRange = false
                    $0.min = min(first, last)
                    $0.max = max(first, last)
                }
            }
        }
    }

    public func mouseUp(_ e: CanvasEvent) {
        activeLayerID = nil
        startMouse = nil
    }

    public func mouseMoved(_ e: CanvasEvent) {}
    public func keyDown(_ key: CanvasKey) -> Bool { false }
    public func overlay() -> [SceneItem] { [] }
}

import AppKit
import CoreGraphics
import DavisCore
import DavisPlot
import Foundation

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
            let geom = ctx.scene.layers.first(where: { $0.layerID == lid })
        else { return }
        let rect = CGRect(
            x: min(start.x, e.point.x), y: min(start.y, e.point.y),
            width: abs(e.point.x - start.x), height: abs(e.point.y - start.y))
        guard rect.width >= 4, rect.height >= 4 else { return }

        let x0 = geom.bottomMap.toData(rect.minX)
        let x1 = geom.bottomMap.toData(rect.maxX)
        let y0 = geom.leftMap.toData(rect.minY)
        let y1 = geom.leftMap.toData(rect.maxY)

        ctx.performEdit(String(localized: "Zoom"), coalesceKey: nil) { state in
            try state.updateAxis(figure: ctx.figureID, layer: lid, position: .bottom) { axis in
                axis.autoRange = false
                axis.min = min(x0, x1)
                axis.max = max(x0, x1)
            }
            try state.updateAxis(figure: ctx.figureID, layer: lid, position: .left) { axis in
                axis.autoRange = false
                axis.min = min(y0, y1)
                axis.max = max(y0, y1)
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
    private var startX: (Double, Double)?
    private var startY: (Double, Double)?
    private var plotRect: CGRect = .zero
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
            let geom = ctx.scene.layers.first(where: { $0.plotRect.contains(e.point) })
        else { return }
        activeLayerID = geom.layerID
        startMouse = e.point
        startX = (geom.bottomMap.domainMin, geom.bottomMap.domainMax)
        startY = (geom.leftMap.domainMin, geom.leftMap.domainMax)
        plotRect = geom.plotRect
        coalesceKey = "pan-\(UUID().uuidString)"
    }

    public func mouseDragged(_ e: CanvasEvent) {
        guard let ctx = context, let lid = activeLayerID, let start = startMouse,
            let sx = startX, let sy = startY
        else { return }
        let shiftX = -Double((e.point.x - start.x) / max(1, plotRect.width)) * (sx.1 - sx.0)
        let shiftY = -Double((e.point.y - start.y) / max(1, plotRect.height)) * (sy.1 - sy.0)
        ctx.performEdit(String(localized: "Pan"), coalesceKey: coalesceKey) { state in
            try state.updateAxis(figure: ctx.figureID, layer: lid, position: .bottom) { axis in
                axis.autoRange = false
                axis.min = sx.0 + shiftX
                axis.max = sx.1 + shiftX
            }
            try state.updateAxis(figure: ctx.figureID, layer: lid, position: .left) { axis in
                axis.autoRange = false
                axis.min = sy.0 + shiftY
                axis.max = sy.1 + shiftY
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

import AppKit
import CoreGraphics
import DavisCore
import DavisPlot
import Foundation

/// Text annotation tool: click to place a TextAnnotation and edit it in place (UI §8.3).
public final class TextTool: CanvasTool {
    public weak var context: CanvasToolContext?

    public init(context: CanvasToolContext? = nil) {
        self.context = context
    }

    public var hint: String { String(localized: "Click on the figure to place text") }
    public var cursor: NSCursor { .iBeam }

    public func mouseDown(_ e: CanvasEvent) {
        guard let ctx = context,
            let geom = ctx.scene.layers.first(where: { $0.plotRect.contains(e.point) }) ?? ctx.scene.layers.first
        else { return }
        let dataX = geom.bottomMap.toData(e.point.x)
        let dataY = geom.leftMap.toData(e.point.y)
        let ann = TextAnnotation(text: String(localized: "Label"), x: dataX, y: dataY, pageCoordinates: false)
        ctx.performEdit(String(localized: "Add Text"), coalesceKey: nil) { state in
            guard var fig = state.figures[ctx.figureID],
                let idx = fig.layers.firstIndex(where: { $0.id == geom.layerID })
            else { return }
            fig.layers[idx].annotations.append(.text(ann))
            fig.revision &+= 1
            state.figures[ctx.figureID] = fig
        }
        let ref = ElementRef.annotation(layer: geom.layerID, id: ann.id)
        ctx.selection.select(ref)
        ctx.beginTextEdit(for: ref)
    }

    public func mouseDragged(_ e: CanvasEvent) {}
    public func mouseUp(_ e: CanvasEvent) {}
    public func mouseMoved(_ e: CanvasEvent) {}
    public func keyDown(_ key: CanvasKey) -> Bool { false }
    public func overlay() -> [SceneItem] { [] }
}

/// Line / Arrow annotation tool: drag to draw a LineAnnotation (UI §8.3).
public final class LineAnnotationTool: CanvasTool {
    public weak var context: CanvasToolContext?
    public let arrowHead: Bool
    private var startPoint: CGPoint?
    private var currentPoint: CGPoint?
    private var activeLayerID: UUID?

    public init(arrowHead: Bool, context: CanvasToolContext? = nil) {
        self.arrowHead = arrowHead
        self.context = context
    }

    public var hint: String {
        arrowHead
            ? String(localized: "Drag to draw an arrow")
            : String(localized: "Drag to draw a line")
    }

    public var cursor: NSCursor { .crosshair }

    public func mouseDown(_ e: CanvasEvent) {
        guard let ctx = context,
            let geom = ctx.scene.layers.first(where: { $0.plotRect.contains(e.point) }) ?? ctx.scene.layers.first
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
            hypot(e.point.x - start.x, e.point.y - start.y) >= 4
        else { return }

        var ann = LineAnnotation()
        ann.x1 = geom.bottomMap.toData(start.x)
        ann.y1 = geom.leftMap.toData(start.y)
        ann.x2 = geom.bottomMap.toData(e.point.x)
        ann.y2 = geom.leftMap.toData(e.point.y)
        ann.arrowHead = arrowHead
        ann.pageCoordinates = false

        let title = arrowHead ? String(localized: "Add Arrow") : String(localized: "Add Line")
        ctx.performEdit(title, coalesceKey: nil) { state in
            guard var fig = state.figures[ctx.figureID],
                let idx = fig.layers.firstIndex(where: { $0.id == lid })
            else { return }
            fig.layers[idx].annotations.append(.line(ann))
            fig.revision &+= 1
            state.figures[ctx.figureID] = fig
        }
        ctx.selection.select(.annotation(layer: lid, id: ann.id))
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
        guard let a = startPoint, let b = currentPoint else { return [] }
        return [
            SceneItem(
                element: .figure, shape: .path(.line(from: a, to: b)),
                stroke: StrokeStyle(color: RGBA(0.1, 0.1, 0.1, 0.8), width: 1.25))
        ]
    }
}

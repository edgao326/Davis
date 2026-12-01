import AppKit
import CoreGraphics
import DavisCore
import DavisPlot
import Foundation

/// Pointer (Select) tool: hit-test selection, drag legend/annotations/axes,
/// Option-drag data points, Delete to mask a selected point, double-click text (UI §8.2, §8.3).
public final class PointerTool: CanvasTool {
    public weak var context: CanvasToolContext?

    private enum DragMode {
        case none
        case legend(layerID: UUID, startNormalized: CGPoint, startMouse: CGPoint, plot: CGRect)
        case annotation(layerID: UUID, annID: UUID, startMouse: CGPoint)
        case axisPan(layerID: UUID, position: AxisPosition, startMin: Double, startMax: Double, startMouse: CGPoint, plot: CGRect)
        case movePoint(layerID: UUID, seriesID: UUID, row: Int, tableID: UUID, xColID: UUID?, yColID: UUID)
    }

    private var drag: DragMode = .none
    private var dragCoalesceID = UUID().uuidString

    public init(context: CanvasToolContext? = nil) {
        self.context = context
    }

    public var hint: String {
        String(localized: "Click to select · Double-click text to edit · Option-drag a point to move it")
    }

    public var cursor: NSCursor { .arrow }

    public func mouseDown(_ e: CanvasEvent) {
        guard let ctx = context, let figure = ctx.figure else { return }
        let hit = hitTest(ctx.scene, at: e.point) ?? .figure
        ctx.selection.select(hit)
        dragCoalesceID = "drag-\(UUID().uuidString)"

        if e.clickCount >= 2 {
            switch hit {
            case .layerTitle, .axisTitle, .annotation:
                ctx.beginTextEdit(for: hit)
                return
            default:
                break
            }
        }

        switch hit {
        case .legend(let lid):
            if let layer = figure.layers.first(where: { $0.id == lid }),
                let geom = ctx.scene.layers.first(where: { $0.layerID == lid })
            {
                let norm: CGPoint
                if case .custom(let nx, let ny) = layer.legend.position {
                    norm = CGPoint(x: nx, y: ny)
                } else {
                    let nx = (e.point.x - geom.plotRect.minX) / max(1, geom.plotRect.width)
                    let ny = (e.point.y - geom.plotRect.minY) / max(1, geom.plotRect.height)
                    norm = CGPoint(x: nx, y: ny)
                }
                drag = .legend(layerID: lid, startNormalized: norm, startMouse: e.point, plot: geom.plotRect)
            }

        case .annotation(let lid, let aid):
            drag = .annotation(layerID: lid, annID: aid, startMouse: e.point)

        case .axis(let lid, let pos), .tickLabels(let lid, let pos):
            if let geom = ctx.scene.layers.first(where: { $0.layerID == lid }) {
                let map = scaleMap(for: pos, in: geom)
                drag = .axisPan(
                    layerID: lid, position: pos,
                    startMin: map.domainMin, startMax: map.domainMax,
                    startMouse: e.point, plot: geom.plotRect)
            }

        case .point(let lid, let sid, let row) where e.option:
            if let layer = figure.layers.first(where: { $0.id == lid }),
                let series = layer.series.first(where: { $0.id == sid }),
                case .columns(let tid, let xid, let yid, _, _, _) = series.source,
                ctx.projectState.tables[tid] != nil,
                ctx.scene.layers.contains(where: { $0.layerID == lid })
            {
                drag = .movePoint(
                    layerID: lid, seriesID: sid, row: row,
                    tableID: tid, xColID: xid, yColID: yid)
            }

        default:
            drag = .none
        }
        ctx.invalidateOverlay()
    }

    public func mouseDragged(_ e: CanvasEvent) {
        guard let ctx = context else { return }
        switch drag {
        case .none:
            break

        case .legend(let lid, let startNorm, let startMouse, let plot):
            let dx = (e.point.x - startMouse.x) / max(1, plot.width)
            let dy = (e.point.y - startMouse.y) / max(1, plot.height)
            let nx = Double(startNorm.x + dx)
            let ny = Double(startNorm.y + dy)
            ctx.performEdit(String(localized: "Move Legend"), coalesceKey: dragCoalesceID) { state in
                guard var fig = state.figures[ctx.figureID],
                    let idx = fig.layers.firstIndex(where: { $0.id == lid })
                else { return }
                fig.layers[idx].legend.position = .custom(x: nx, y: ny)
                fig.revision &+= 1
                state.figures[ctx.figureID] = fig
            }

        case .annotation(let lid, let aid, let startMouse):
            let dx = e.point.x - startMouse.x
            let dy = e.point.y - startMouse.y
            drag = .annotation(layerID: lid, annID: aid, startMouse: e.point)
            moveAnnotation(layerID: lid, annID: aid, dx: dx, dy: dy, in: ctx)

        case .axisPan(let lid, let pos, let sMin, let sMax, let startMouse, let plot):
            let horizontal = (pos == .bottom || pos == .top)
            let span = sMax - sMin
            let deltaPx = horizontal ? (e.point.x - startMouse.x) : (e.point.y - startMouse.y)
            let sizePx = horizontal ? max(1, plot.width) : max(1, plot.height)
            let shift = -Double(deltaPx / sizePx) * span
            ctx.performEdit(String(localized: "Pan Axis"), coalesceKey: dragCoalesceID) { state in
                try state.updateAxis(figure: ctx.figureID, layer: lid, edge: pos) { axis in
                    axis.autoRange = false
                    axis.min = sMin + shift
                    axis.max = sMax + shift
                }
            }

        case .movePoint(let lid, let sid, let row, let tid, let xid, let yid):
            guard let geom = ctx.scene.layers.first(where: { $0.layerID == lid }),
                let layer = ctx.figure?.layers.first(where: { $0.id == lid }),
                let series = layer.series.first(where: { $0.id == sid }) else { return }
            let newX = (series.xAxis == .top ? geom.topMap : geom.bottomMap).toData(e.point.x)
            let newY = (series.yAxis == .right ? geom.rightMap : geom.leftMap).toData(e.point.y)
            ctx.performEdit(String(localized: "Move Point"), coalesceKey: dragCoalesceID) { state in
                guard let table = state.tables[tid] else { return }
                if let yIdx = table.columns.firstIndex(where: { $0.id == yid }) {
                    try state.setCell(table: tid, column: yIdx, row: row, text: "\(newY)")
                }
                if let xid, let xIdx = table.columns.firstIndex(where: { $0.id == xid }) {
                    try state.setCell(table: tid, column: xIdx, row: row, text: "\(newX)")
                }
            }
        }
    }

    public func mouseUp(_ e: CanvasEvent) {
        drag = .none
    }

    public func mouseMoved(_ e: CanvasEvent) {}

    public func keyDown(_ key: CanvasKey) -> Bool {
        guard let ctx = context, let figure = ctx.figure else { return false }
        if key == .delete {
            switch ctx.selection.element {
            case .point(let lid, let sid, let row):
                if let layer = figure.layers.first(where: { $0.id == lid }),
                    let series = layer.series.first(where: { $0.id == sid }),
                    case .columns(let tid, _, let yid, _, _, _) = series.source,
                    let table = ctx.projectState.tables[tid],
                    let yIdx = table.columns.firstIndex(where: { $0.id == yid })
                {
                    ctx.performEdit(String(localized: "Mask Point"), coalesceKey: nil) { state in
                        try state.mask(table: tid, column: yIdx, rows: row..<(row + 1))
                    }
                    return true
                }
            case .annotation(let lid, let aid):
                ctx.performEdit(String(localized: "Delete Annotation"), coalesceKey: nil) { state in
                    guard var fig = state.figures[ctx.figureID],
                        let idx = fig.layers.firstIndex(where: { $0.id == lid })
                    else { return }
                    fig.layers[idx].annotations.removeAll { $0.id == aid }
                    fig.revision &+= 1
                    state.figures[ctx.figureID] = fig
                }
                ctx.selection.select(.layer(lid))
                return true
            default:
                break
            }
        }
        return false
    }

    public func overlay() -> [SceneItem] {
        guard let ctx = context else { return [] }
        let sel = ctx.selection.element
        guard sel != .figure else { return [] }

        let accent = RGBA(0.0, 0.45, 0.95, 1.0)
        var out: [SceneItem] = []

        if case .series(let lid, let sid) = sel {
            // Highlight points (like mockup 01-main-window) or series path bounding box.
            let matching = ctx.scene.items.filter {
                if case .point(let l, let s, _) = $0.element { return l == lid && s == sid }
                return false
            }
            if !matching.isEmpty {
                for item in matching {
                    if case .path(let p) = item.shape {
                        let box = p.boundingBox.insetBy(dx: -2, dy: -2)
                        out.append(
                            SceneItem(
                                element: sel, shape: .path(.rect(box)),
                                stroke: StrokeStyle(color: accent, width: 0.75)))
                    }
                }
                return out
            }
        }

        // General bounding box for selected element.
        var union = CGRect.null
        for item in ctx.scene.items where item.element == sel {
            switch item.shape {
            case .path(let p): union = union.union(p.boundingBox)
            case .image(_, let r): union = union.union(r)
            case .text(let b, let anchor, let align, _):
                let m = TextMeasurer.measure(b)
                let x = align.horizontal == .center ? anchor.x - m.width / 2
                    : (align.horizontal == .trailing ? anchor.x - m.width : anchor.x)
                let y = align.vertical == .middle ? anchor.y - m.height / 2
                    : (align.vertical == .top ? anchor.y - m.height : anchor.y)
                union = union.union(CGRect(x: x, y: y, width: m.width, height: m.height))
            }
        }
        if !union.isNull {
            let box = union.insetBy(dx: -3, dy: -3)
            out.append(
                SceneItem(
                    element: sel, shape: .path(.rect(box)),
                    stroke: StrokeStyle(color: accent, width: 1.0, dash: .dashed)))
            let hs: CGFloat = 4
            for pt in [
                CGPoint(x: box.minX, y: box.minY), CGPoint(x: box.maxX, y: box.minY),
                CGPoint(x: box.minX, y: box.maxY), CGPoint(x: box.maxX, y: box.maxY),
            ] {
                out.append(
                    SceneItem(
                        element: sel,
                        shape: .path(.rect(CGRect(x: pt.x - hs / 2, y: pt.y - hs / 2, width: hs, height: hs))),
                        stroke: StrokeStyle(color: accent, width: 0.75),
                        fill: .white))
            }
        }
        return out
    }

    private func scaleMap(for pos: AxisPosition, in geom: LayerGeometry) -> ScaleMap {
        switch pos {
        case .bottom: return geom.bottomMap
        case .left: return geom.leftMap
        case .top: return geom.topMap
        case .right: return geom.rightMap
        }
    }

    private func moveAnnotation(
        layerID: UUID, annID: UUID, dx: CGFloat, dy: CGFloat, in ctx: CanvasToolContext
    ) {
        guard let geom = ctx.scene.layers.first(where: { $0.layerID == layerID }),
            let fig = ctx.figure
        else { return }
        ctx.performEdit(String(localized: "Move Annotation"), coalesceKey: dragCoalesceID) { state in
            guard var f = state.figures[ctx.figureID],
                let lIdx = f.layers.firstIndex(where: { $0.id == layerID }),
                let aIdx = f.layers[lIdx].annotations.firstIndex(where: { $0.id == annID })
            else { return }
            let dDataX = geom.bottomMap.toData(geom.plotRect.minX + dx) - geom.bottomMap.toData(geom.plotRect.minX)
            let dDataY = geom.leftMap.toData(geom.plotRect.minY + dy) - geom.leftMap.toData(geom.plotRect.minY)
            let dPageX = Double(dx) / max(1, f.width)
            let dPageY = Double(dy) / max(1, f.height)
            switch f.layers[lIdx].annotations[aIdx] {
            case .text(var t):
                t.x += t.pageCoordinates ? dPageX : dDataX
                t.y += t.pageCoordinates ? dPageY : dDataY
                f.layers[lIdx].annotations[aIdx] = .text(t)
            case .line(var l):
                let sx = l.pageCoordinates ? dPageX : dDataX
                let sy = l.pageCoordinates ? dPageY : dDataY
                l.x1 += sx; l.x2 += sx; l.y1 += sy; l.y2 += sy
                f.layers[lIdx].annotations[aIdx] = .line(l)
            case .image(var img):
                img.x += img.pageCoordinates ? dPageX : dDataX
                img.y += img.pageCoordinates ? dPageY : dDataY
                f.layers[lIdx].annotations[aIdx] = .image(img)
            }
            f.revision &+= 1
            state.figures[ctx.figureID] = f
            _ = fig
        }
    }
}

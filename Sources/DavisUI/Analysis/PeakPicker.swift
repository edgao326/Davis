import AppKit
import DavisCore
import DavisPlot
import Foundation

/// Multi-peak centre picking tool (UI design §12): clicks add peak centres,
/// Return finishes and writes them into the active AnalysisDraft, Esc cancels.
public final class PeakPickerTool: CanvasTool {
    private unowned let context: CanvasToolContext
    public private(set) var pickedCentres: [Double] = []
    public var onCommit: (([Double]) -> Void)?

    public init(context: CanvasToolContext, onCommit: (([Double]) -> Void)? = nil) {
        self.context = context
        self.onCommit = onCommit
    }

    public var hint: String {
        String(localized: "Click each peak centre · Return to finish · Esc to cancel")
    }

    public var cursor: NSCursor { .crosshair }

    public func mouseDown(_ e: CanvasEvent) {
        guard let geom = context.scene.layers.first, geom.plotRect.contains(e.point) else { return }
        let xVal = geom.bottomMap.toData(e.point.x)
        pickedCentres.append(xVal)
        context.setStatusHint("Picked \(pickedCentres.count) peak centres · Return to finish · Esc to cancel")
        context.invalidateOverlay()
    }

    public func mouseDragged(_ e: CanvasEvent) {}
    public func mouseUp(_ e: CanvasEvent) {}
    public func mouseMoved(_ e: CanvasEvent) {}

    public func keyDown(_ key: CanvasKey) -> Bool {
        switch key {
        case .enter:
            let sorted = pickedCentres.sorted()
            pickedCentres = []
            onCommit?(sorted)
            context.invalidateOverlay()
            return true
        case .escape:
            pickedCentres = []
            onCommit?([])
            context.invalidateOverlay()
            return true
        default:
            return false
        }
    }

    public func overlay() -> [SceneItem] {
        guard let geom = context.scene.layers.first else { return [] }
        let accent = RGBA(0.0, 0.45, 0.85, 0.9)
        return pickedCentres.compactMap { xc -> SceneItem? in
            guard let px = geom.bottomMap.toPlot(xc) else { return nil }
            var path = ScenePath()
            path.move(to: CGPoint(x: px, y: geom.plotRect.minY))
            path.line(to: CGPoint(x: px, y: geom.plotRect.maxY))
            return SceneItem(
                element: .figure,
                shape: .path(path),
                stroke: StrokeStyle(color: accent, width: 1.0, dash: .dashed))
        }
    }
}

/// Interactive Translate tool (Vertical or Horizontal): click a point on the
/// selected series, then click the target position to shift the column.
public final class TranslateTool: CanvasTool {
    private unowned let context: CanvasToolContext
    private let vertical: Bool
    private var anchorData: (x: Double, y: Double)?
    public var onDone: (() -> Void)?

    public init(context: CanvasToolContext, vertical: Bool, onDone: (() -> Void)? = nil) {
        self.context = context
        self.vertical = vertical
        self.onDone = onDone
    }

    public var hint: String {
        vertical
            ? String(localized: "Click a point on the series, then the target Y position · Esc to cancel")
            : String(localized: "Click a point on the series, then the target X position · Esc to cancel")
    }

    public var cursor: NSCursor { .crosshair }

    public func mouseDown(_ e: CanvasEvent) {
        guard let geom = context.scene.layers.first, geom.plotRect.contains(e.point) else { return }
        let xVal = geom.bottomMap.toData(e.point.x)
        let yVal = geom.leftMap.toData(e.point.y)

        guard let anchor = anchorData else {
            anchorData = (xVal, yVal)
            context.setStatusHint(
                vertical
                    ? "Click target Y position · Esc to cancel"
                    : "Click target X position · Esc to cancel")
            return
        }

        let delta = vertical ? (yVal - anchor.y) : (xVal - anchor.x)
        anchorData = nil
        applyShift(delta: delta)
        onDone?()
        context.invalidateOverlay()
    }

    public func mouseDragged(_ e: CanvasEvent) {}
    public func mouseUp(_ e: CanvasEvent) {}
    public func mouseMoved(_ e: CanvasEvent) {}

    public func keyDown(_ key: CanvasKey) -> Bool {
        if key == .escape {
            anchorData = nil
            onDone?()
            context.invalidateOverlay()
            return true
        }
        return false
    }

    public func overlay() -> [SceneItem] { [] }

    private func applyShift(delta: Double) {
        guard let figure = context.figure,
            let series = figure.layers.first?.series.first,
            case .columns(let tid, let xid, let yid, _, _, _) = series.source,
            let table = context.projectState.tables[tid]
        else { return }
        let targetColID = vertical ? yid : (xid ?? yid)
        guard let colIdx = table.columns.firstIndex(where: { $0.id == targetColID }) else { return }
        let colName = table.columns[colIdx].name

        context.performEdit(String(localized: "Translate Series"), coalesceKey: nil) { state in
            guard let tbl = state.tables[tid], case .number(var vals) = tbl.columns[colIdx].values else { return }
            vals = vals.map { $0.isFinite ? $0 + delta : $0 }
            try state.setValues(table: tid, column: colIdx, values: vals)
        }
        let formatted = String(format: "%.4g", delta).replacingOccurrences(of: "-", with: "\u{2212}")
        context.setStatusHint("Shifted \(colName) by \(formatted)")
    }
}

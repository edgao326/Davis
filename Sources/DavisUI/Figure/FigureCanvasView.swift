import AppKit
import CoreGraphics
import DavisCore
import DavisPlot
import SwiftUI

/// The AppKit figure canvas view: draws the backdrop, white paper page with hairline border,
/// cached Scene via CGSceneRenderer, and active tool overlay; handles zoom, pan, scroll-over-axis,
/// and routes pointer/keyboard events to the active `CanvasTool` (UI §8.1–8.3, part-3 M5).
public final class FigureCanvasNSView: NSView, CanvasToolContext {
    public let figureID: UUID
    public let project: ProjectModel
    public let workspace: WorkspaceModel
    public let selection: CanvasSelection

    public private(set) var scene: DavisPlot.Scene = DavisPlot.Scene(size: CGSize(width: 432, height: 324))
    private var cachedCacheKey: String = ""

    /// `nil` means "fit to viewport (capped at 200%)".
    public var manualZoom: CGFloat? = nil
    public var panOffset: CGPoint = .zero
    public var onBeginTextEdit: ((ElementRef, CGRect) -> Void)?
    public var onContextMenu: ((ElementRef, CGPoint) -> NSMenu?)?

    private var tools: [CanvasToolKind: CanvasTool] = [:]
    private var trackingArea: NSTrackingArea?

    public init(figureID: UUID, project: ProjectModel, workspace: WorkspaceModel, selection: CanvasSelection) {
        self.figureID = figureID
        self.project = project
        self.workspace = workspace
        self.selection = selection
        super.init(frame: .zero)
        wantsLayer = true
        tools[.pointer] = PointerTool(context: self)
        tools[.zoom] = ZoomTool(context: self)
        tools[.pan] = PanTool(context: self)
        tools[.dataReader] = DataReaderTool(context: self)
        tools[.range] = RangeTool(context: self)
        tools[.text] = TextTool(context: self)
        tools[.line] = LineAnnotationTool(arrowHead: false, context: self)
        tools[.arrow] = LineAnnotationTool(arrowHead: true, context: self)
        tools[.peakPicker] = PeakPickerTool(context: self) { [weak self] centres in
            guard let self else { return }
            if !centres.isEmpty, let draft = self.workspace.analysisDraft,
                case .fit(var fit) = draft.spec
            {
                fit.centres = centres
                draft.spec = .fit(fit)
            }
            self.workspace.activeTool = .pointer
        }
        tools[.translateVertical] = TranslateTool(context: self, vertical: true) { [weak self] in
            self?.workspace.activeTool = .pointer
        }
        tools[.translateHorizontal] = TranslateTool(context: self, vertical: false) { [weak self] in
            self?.workspace.activeTool = .pointer
        }
        rebuildSceneIfNeeded()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    public override var acceptsFirstResponder: Bool { true }
    public override var isFlipped: Bool { false }

    public var figure: Figure? { project.state.figures[figureID] }
    public var projectState: ProjectState { project.state }

    public var dataRange: FigureDataRange? {
        get { workspace.figureRanges[figureID] }
        set { workspace.figureRanges[figureID] = newValue }
    }

    public var activeTool: CanvasTool {
        tools[workspace.activeTool] ?? tools[.pointer]!
    }

    public func performEdit(
        _ title: String, coalesceKey: String?, _ body: (inout ProjectState) throws -> Void
    ) {
        _ = project.perform(title, coalesce: coalesceKey, body)
        rebuildSceneIfNeeded()
        needsDisplay = true
    }

    public func beginTextEdit(for element: ElementRef) {
        let rect = pageToViewRect(boundingBox(of: element))
        onBeginTextEdit?(element, rect)
    }

    public func setStatusHint(_ text: String) {
        workspace.hint = text
    }

    public func invalidateOverlay() {
        needsDisplay = true
    }

    public func zoomIn() {
        let cur = effectiveScale()
        manualZoom = min(8.0, cur * 1.25)
        needsDisplay = true
    }

    public func zoomOut() {
        let cur = effectiveScale()
        manualZoom = max(0.2, cur / 1.25)
        needsDisplay = true
    }

    public func zoomToFit() {
        manualZoom = nil
        panOffset = .zero
        needsDisplay = true
    }

    public func rescaleAllAxes() {
        performEdit(String(localized: "Rescale to Show All"), coalesceKey: nil) { state in
            guard var fig = state.figures[figureID] else { return }
            for i in fig.layers.indices {
                fig.layers[i].bottom.autoRange = true
                fig.layers[i].left.autoRange = true
                fig.layers[i].top.autoRange = true
                fig.layers[i].right.autoRange = true
            }
            fig.revision &+= 1
            state.figures[figureID] = fig
        }
    }

    public func rebuildSceneIfNeeded() {
        guard let fig = figure else { return }
        var key = "\(fig.revision)-\(project.revision)"
        for layer in fig.layers {
            for s in layer.series {
                switch s.source {
                case .columns(let tid, _, _, _, _, _):
                    if let t = project.state.tables[tid] {
                        let revs = t.columns.map { "\($0.revision)" }.joined(separator: ",")
                        key += "-t\(revs)"
                    }
                case .matrix(let mid):
                    if let m = project.state.matrices[mid] { key += "-m\(m.revision)" }
                case .function:
                    break
                }
            }
        }
        guard key != cachedCacheKey else { return }
        cachedCacheKey = key
        scene = SceneBuilder.build(fig, data: project.state)
    }

    private func effectiveScale() -> CGFloat {
        if let manualZoom { return manualZoom }
        let pad: CGFloat = 32
        let availW = max(40, bounds.width - pad * 2)
        let availH = max(40, bounds.height - pad * 2)
        let sx = availW / max(1, scene.size.width)
        let sy = availH / max(1, scene.size.height)
        return min(2.0, min(sx, sy))
    }

    private func pageOriginInView(scale: CGFloat) -> CGPoint {
        let w = scene.size.width * scale
        let h = scene.size.height * scale
        return CGPoint(
            x: (bounds.width - w) / 2 + panOffset.x,
            y: (bounds.height - h) / 2 + panOffset.y)
    }

    private func viewToPage(_ pt: CGPoint) -> CGPoint {
        let scale = effectiveScale()
        let origin = pageOriginInView(scale: scale)
        return CGPoint(x: (pt.x - origin.x) / scale, y: (pt.y - origin.y) / scale)
    }

    private func pageToViewRect(_ rect: CGRect) -> CGRect {
        let scale = effectiveScale()
        let origin = pageOriginInView(scale: scale)
        return CGRect(
            x: origin.x + rect.minX * scale,
            y: origin.y + rect.minY * scale,
            width: rect.width * scale,
            height: rect.height * scale)
    }

    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect],
            owner: self, userInfo: nil)
        addTrackingArea(area)
        trackingArea = area
    }

    public override func draw(_ dirtyRect: NSRect) {
        rebuildSceneIfNeeded()
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        // Backdrop
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let backdrop = isDark ? CGColor(gray: 0.12, alpha: 1) : CGColor(gray: 0.92, alpha: 1)
        ctx.setFillColor(backdrop)
        ctx.fill(bounds)

        let scale = effectiveScale()
        let origin = pageOriginInView(scale: scale)
        let pageRect = CGRect(
            x: origin.x, y: origin.y,
            width: scene.size.width * scale, height: scene.size.height * scale)

        // Subtle shadow + hairline page border (paper stays white even in dark mode).
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -1), blur: 4, color: CGColor(gray: 0, alpha: 0.14))
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(pageRect)
        ctx.restoreGState()

        ctx.saveGState()
        ctx.translateBy(x: origin.x, y: origin.y)
        ctx.scaleBy(x: scale, y: scale)
        CGSceneRenderer.draw(scene, in: ctx)

        // Tool overlay (selection outline, zoom rect, data reader, range markers, draft line).
        var overlayItems = activeTool.overlay()
        if let preview = workspace.analysisPreview, preview.figureID == figureID,
            !preview.points.isEmpty, let geom = scene.layers.first
        {
            var path = ScenePath()
            var started = false
            for pt in preview.points {
                guard let px = geom.bottomMap.toPlot(pt.0), let py = geom.leftMap.toPlot(pt.1) else {
                    started = false
                    continue
                }
                let p = CGPoint(x: px, y: py)
                if !started {
                    path.move(to: p)
                    started = true
                } else {
                    path.line(to: p)
                }
            }
            overlayItems.append(
                SceneItem(
                    element: .figure,
                    shape: .path(path),
                    stroke: StrokeStyle(color: FigureTheme.plain.ink, width: 1.25, dash: .dashed)))
        }
        if !overlayItems.isEmpty {
            let overlayScene = DavisPlot.Scene(size: scene.size, items: overlayItems, layers: scene.layers)
            CGSceneRenderer.draw(overlayScene, in: ctx)
        }
        ctx.restoreGState()

        // Hairline page border
        ctx.setStrokeColor(isDark ? CGColor(gray: 0.35, alpha: 1) : CGColor(gray: 0.78, alpha: 1))
        ctx.setLineWidth(1.0)
        ctx.stroke(pageRect.insetBy(dx: 0.5, dy: 0.5))
    }

    private func makeEvent(_ event: NSEvent) -> CanvasEvent {
        let local = convert(event.locationInWindow, from: nil)
        let flags = event.modifierFlags
        return CanvasEvent(
            point: viewToPage(local),
            shift: flags.contains(.shift),
            option: flags.contains(.option),
            command: flags.contains(.command),
            clickCount: event.clickCount)
    }

    public override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        activeTool.mouseDown(makeEvent(event))
        workspace.figureSelection = selection.element
    }

    public override func mouseDragged(with event: NSEvent) {
        activeTool.mouseDragged(makeEvent(event))
        updateCursorCoords(viewToPage(convert(event.locationInWindow, from: nil)))
    }

    public override func mouseUp(with event: NSEvent) {
        activeTool.mouseUp(makeEvent(event))
    }

    public override func mouseMoved(with event: NSEvent) {
        let e = makeEvent(event)
        activeTool.mouseMoved(e)
        updateCursorCoords(e.point)
    }

    public override func scrollWheel(with event: NSEvent) {
        let pagePt = viewToPage(convert(event.locationInWindow, from: nil))
        let hit = DavisPlot.hitTest(scene, at: pagePt) ?? .figure
        if case .axis(let lid, let pos) = hit,
            let geom = scene.layers.first(where: { $0.layerID == lid })
        {
            let factor = event.scrollingDeltaY > 0 ? 0.9 : 1.1
            let map: ScaleMap
            switch pos {
            case .bottom: map = geom.bottomMap
            case .left: map = geom.leftMap
            case .top: map = geom.topMap
            case .right: map = geom.rightMap
            }
            let center = (map.domainMin + map.domainMax) / 2
            let half = (map.domainMax - map.domainMin) / 2 * factor
            performEdit(String(localized: "Zoom Axis"), coalesceKey: "scroll-zoom-\(pos.rawValue)") { state in
                try state.updateAxis(figure: figureID, layer: lid, edge: pos) { axis in
                    axis.autoRange = false
                    axis.min = center - half
                    axis.max = center + half
                }
            }
            return
        }
        if manualZoom != nil {
            panOffset.x += event.scrollingDeltaX
            panOffset.y -= event.scrollingDeltaY
            needsDisplay = true
        }
    }

    public override func magnify(with event: NSEvent) {
        let cur = effectiveScale()
        manualZoom = min(8.0, max(0.2, cur * (1.0 + event.magnification)))
        needsDisplay = true
    }

    public override func keyDown(with event: NSEvent) {
        let mapped: CanvasKey?
        switch event.keyCode {
        case 123: mapped = .leftArrow
        case 124: mapped = .rightArrow
        case 125: mapped = .downArrow
        case 126: mapped = .upArrow
        case 51, 117: mapped = .delete
        case 53: mapped = .escape
        case 36, 76: mapped = .enter
        default: mapped = nil
        }
        if let mapped, activeTool.keyDown(mapped) { return }
        super.keyDown(with: event)
    }

    public override func menu(for event: NSEvent) -> NSMenu? {
        let pagePt = viewToPage(convert(event.locationInWindow, from: nil))
        let hit = DavisPlot.hitTest(scene, at: pagePt) ?? .figure
        selection.select(hit)
        workspace.figureSelection = hit
        needsDisplay = true
        return onContextMenu?(hit, pagePt)
    }

    private func updateCursorCoords(_ pagePt: CGPoint) {
        if let geom = scene.layers.first(where: { $0.plotRect.contains(pagePt) }) {
            let x = geom.bottomMap.toData(pagePt.x)
            let y = geom.leftMap.toData(pagePt.y)
            workspace.cursorCoords = String(format: "x = %.5g   y = %.5g", x, y)
        } else {
            workspace.cursorCoords = ""
        }
    }

    private func boundingBox(of element: ElementRef) -> CGRect {
        var union = CGRect.null
        for item in scene.items where item.element == element {
            switch item.shape {
            case .path(let p): union = union.union(p.boundingBox)
            case .image(_, let r): union = union.union(r)
            case .text(let b, let anchor, _, _):
                let m = TextMeasurer.measure(b)
                union = union.union(CGRect(x: anchor.x - m.width / 2, y: anchor.y - m.height / 2, width: max(80, m.width), height: max(20, m.height)))
            }
        }
        return union.isNull ? CGRect(x: scene.size.width / 2 - 50, y: scene.size.height / 2 - 12, width: 100, height: 24) : union
    }
}

/// SwiftUI wrapper for `FigureCanvasNSView`.
public struct FigureCanvasRepresentable: NSViewRepresentable {
    let figureID: UUID
    let project: ProjectModel
    let workspace: WorkspaceModel
    let selection: CanvasSelection
    let revision: Int
    let onReady: (FigureCanvasNSView) -> Void

    public func makeNSView(context: Context) -> FigureCanvasNSView {
        let view = FigureCanvasNSView(
            figureID: figureID, project: project, workspace: workspace, selection: selection)
        DispatchQueue.main.async { onReady(view) }
        return view
    }

    public func updateNSView(_ nsView: FigureCanvasNSView, context: Context) {
        nsView.rebuildSceneIfNeeded()
        nsView.needsDisplay = true
    }
}

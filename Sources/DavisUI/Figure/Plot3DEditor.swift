import AppKit
import DavisCore
import DavisPlot
import SwiftUI

struct Plot3DEditor: View {
    let figureID: UUID
    let workspace: WorkspaceModel
    let project: ProjectModel

    var body: some View {
        let _ = project.revision
        let isActive = workspace.activeItem == .figure(figureID)
        VStack(spacing: 0) {
            HStack(spacing: DS.Space.m) {
                Text(String(localized: "Drag to rotate. Scroll or pinch to zoom."))
                    .font(DS.Fonts.control)
                    .foregroundStyle(DS.secondaryLabel)
                Spacer()
                Button(String(localized: "Reset View")) { reset() }
                    .controlSize(.small)
                    .help(String(localized: "Reset rotation and zoom."))
            }
            .padding(.horizontal, DS.Space.m)
            .padding(.vertical, DS.Space.s)
            Divider()
            Plot3DCanvas(figureID: figureID, project: project, revision: project.revision)
        }
        .onChange(of: isActive, initial: true) {
            guard isActive else { return }
            var actions = FigureActions()
            actions.zoomIn = { [weak project, figureID] in project?.zoomPlot(figureID, by: 1.25) }
            actions.zoomOut = { [weak project, figureID] in project?.zoomPlot(figureID, by: 0.8) }
            actions.zoomToFit = { [weak project, figureID] in project?.resetPlot(figureID) }
            actions.rescaleAll = actions.zoomToFit
            workspace.figureActions = actions
            workspace.cursorCoords = ""
            workspace.hint = ""
        }
    }

    private func reset() {
        project.resetPlot(figureID)
    }
}

private struct Plot3DCanvas: NSViewRepresentable {
    let figureID: UUID
    let project: ProjectModel
    let revision: Int

    func makeNSView(context: Context) -> Plot3DCanvasView {
        Plot3DCanvasView(figureID: figureID, project: project)
    }

    func updateNSView(_ view: Plot3DCanvasView, context: Context) { view.refresh() }
}

private final class Plot3DCanvasView: NSView {
    let figureID: UUID
    let project: ProjectModel
    private var cameraDuringDrag: Plot3DCamera?
    private var scene: DavisPlot.Scene?

    init(figureID: UUID, project: ProjectModel) {
        self.figureID = figureID
        self.project = project
        super.init(frame: .zero)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        refresh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func accessibilityLabel() -> String? {
        project.state.figures[figureID].map { String(localized: "\($0.name), 3D plot") }
    }

    func refresh() {
        guard var figure = project.state.figures[figureID] else { return }
        if let cameraDuringDrag { figure.plot3D?.camera = cameraDuringDrag }
        scene = SceneBuilder.build(figure, data: project.state)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.setFillColor(DS.NSColors.canvasBackdrop.cgColor)
        context.fill(bounds)
        guard let scene, scene.size.width > 0, scene.size.height > 0 else { return }
        let available = bounds.insetBy(dx: DS.Space.xl, dy: DS.Space.xl)
        let scale = min(available.width / scene.size.width, available.height / scene.size.height)
        guard scale > 0 else { return }
        let rect = CGRect(
            x: bounds.midX - scene.size.width * scale / 2,
            y: bounds.midY - scene.size.height * scale / 2,
            width: scene.size.width * scale, height: scene.size.height * scale)
        context.saveGState()
        context.clip(to: rect)
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: scale, y: scale)
        CGSceneRenderer.draw(scene, in: context)
        context.restoreGState()
        context.setStrokeColor(DS.NSColors.separator.cgColor)
        context.setLineWidth(DS.Size.hairline)
        context.stroke(rect)
    }

    override func mouseDown(with event: NSEvent) {
        cameraDuringDrag = project.state.figures[figureID]?.plot3D?.camera
    }

    override func mouseDragged(with event: NSEvent) {
        cameraDuringDrag?.rotate(horizontal: event.deltaX * 0.6, vertical: -event.deltaY * 0.6)
        refresh()
    }

    override func mouseUp(with event: NSEvent) {
        guard let camera = cameraDuringDrag else { return }
        cameraDuringDrag = nil
        project.setPlotCamera(camera, for: figureID, title: String(localized: "Rotate 3D Plot"))
    }

    override func scrollWheel(with event: NSEvent) {
        zoom(exp(event.scrollingDeltaY * 0.018))
    }

    override func magnify(with event: NSEvent) {
        zoom(1 + event.magnification)
    }

    private func zoom(_ factor: Double) {
        project.zoomPlot(figureID, by: factor, coalesce: "zoom-3d-\(figureID)")
        refresh()
    }
}

private extension ProjectModel {
    func resetPlot(_ id: UUID) {
        setPlotCamera(Plot3DCamera(), for: id, title: String(localized: "Reset View"))
    }

    func zoomPlot(_ id: UUID, by factor: Double, coalesce: String? = nil) {
        guard var camera = state.figures[id]?.plot3D?.camera else { return }
        camera.magnify(by: factor)
        setPlotCamera(camera, for: id, title: String(localized: "Zoom 3D Plot"), coalesce: coalesce)
    }

    func setPlotCamera(_ camera: Plot3DCamera, for id: UUID, title: String, coalesce: String? = nil) {
        guard state.figures[id]?.plot3D?.camera != camera else { return }
        _ = perform(title, coalesce: coalesce) { state in
            state.figures[id]?.plot3D?.camera = camera
            state.figures[id]?.revision &+= 1
        }
    }
}

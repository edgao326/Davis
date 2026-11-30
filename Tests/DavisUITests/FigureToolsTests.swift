import AppKit
import CoreGraphics
import DavisCore
import DavisPlot
import Foundation
import class SwiftUI.NSHostingView
import Testing

@testable import DavisUI

@Suite("FigureToolsTests")
struct FigureToolsTests {
    @MainActor
    @Test func viewZoomCommandsScaleAndRefitA2DFigure() throws {
        var state = ProjectState()
        let figureID = try state.addFigure(name: "Figure")
        let tableID = try state.addTable(name: "Data", rows: 2, columns: 2)
        let project = ProjectModel(state: state)
        let workspace = WorkspaceModel()
        let canvas = FigureCanvasNSView(
            figureID: figureID, project: project, workspace: workspace, selection: CanvasSelection())
        canvas.frame = CGRect(x: 0, y: 0, width: 500, height: 400)
        var actions = FigureActions()
        actions.zoomIn = { [weak canvas] in canvas?.zoomIn() }
        actions.zoomOut = { [weak canvas] in canvas?.zoomOut() }
        actions.zoomToFit = { [weak canvas] in canvas?.zoomToFit() }
        workspace.figureActions = actions
        let context = CommandContext(project: project, workspace: workspace, window: nil)
        let registry = CommandRegistry.standard

        workspace.open(.figure(figureID), state: state)
        #expect(CommandRegistry.run("view.zoomIn", registry: registry, context: context))
        let zoomedIn = try #require(canvas.manualZoom)
        #expect(CommandRegistry.run("view.zoomOut", registry: registry, context: context))
        #expect(try #require(canvas.manualZoom) < zoomedIn)
        canvas.panOffset = CGPoint(x: 30, y: 20)
        #expect(CommandRegistry.run("view.zoomFit", registry: registry, context: context))
        #expect(canvas.manualZoom == nil)
        #expect(canvas.panOffset == .zero)

        workspace.open(.table(tableID), state: state)
        #expect(!CommandRegistry.run("view.zoomIn", registry: registry, context: context))
        #expect(canvas.manualZoom == nil)
    }

    @MainActor
    @Test func switchingFigureTabsReplacesTheNativeCanvasAndScene() throws {
        StandInEditors.register()
        var state = ProjectState()
        let tableID = try state.addTable(name: "Data", rows: 2, columns: 2)
        state.tables[tableID]?.columns[0].role = .x
        state.tables[tableID]?.columns[0].values = .number([1, 2])
        state.tables[tableID]?.columns[1].role = .y
        state.tables[tableID]?.columns[1].values = .number([3, 4])
        let blank = NodeRef.figure(try state.addFigure(name: "Blank"))
        let project = ProjectModel(state: state)
        let workspace = WorkspaceModel()
        workspace.open(.table(tableID), state: state)
        workspace.openInSplit(blank, state: state)
        let host = NSHostingView(rootView: EditorRegistry.editor(
            for: blank, project: project, workspace: workspace))
        host.frame = CGRect(x: 0, y: 0, width: 500, height: 400)
        host.layoutSubtreeIfNeeded()
        let blankCanvas = try #require(figureCanvas(in: host))
        #expect(blankCanvas.figureID == blank.id)

        workspace.activateTab(.table(tableID), pane: 0)
        CommandDefinitions.createPlotFromActiveTable(
            kind: .line, context: CommandContext(project: project, workspace: workspace, window: nil))
        let line = try #require(workspace.activeItem)
        let layer = try #require(project.state.figures[line.id]?.layers.first)
        let series = try #require(layer.series.first)
        host.rootView = EditorRegistry.editor(for: line, project: project, workspace: workspace)
        host.layoutSubtreeIfNeeded()
        let lineCanvas = try #require(figureCanvas(in: host))
        #expect(lineCanvas.figureID == line.id)
        #expect(lineCanvas.scene.items.contains { $0.element == .series(layer: layer.id, id: series.id) })

        workspace.activateTab(blank, pane: 1)
        host.rootView = EditorRegistry.editor(for: blank, project: project, workspace: workspace)
        host.layoutSubtreeIfNeeded()
        let returnedCanvas = try #require(figureCanvas(in: host))
        #expect(returnedCanvas.figureID == blank.id)
        #expect(returnedCanvas.scene.layers.first?.layerID != layer.id)
    }

    @MainActor
    private func figureCanvas(in view: NSView) -> FigureCanvasNSView? {
        if let canvas = view as? FigureCanvasNSView { return canvas }
        return view.subviews.lazy.compactMap { figureCanvas(in: $0) }.first
    }

    @MainActor
    @Test func closingFigureEditorDetachesCanvasCallbacks() async throws {
        StandInEditors.register()
        var state = ProjectState()
        let figure = NodeRef.figure(try state.addFigure(name: "Figure"))
        let table = NodeRef.table(try state.addTable(name: "Table"))
        let project = ProjectModel(state: state)
        let workspace = WorkspaceModel()
        workspace.open(figure, state: state)
        let host = NSHostingView(rootView: EditorRegistry.editor(
            for: figure, project: project, workspace: workspace))
        host.frame = CGRect(x: 0, y: 0, width: 500, height: 400)
        host.layoutSubtreeIfNeeded()
        let canvas = try #require(figureCanvas(in: host))
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
        try #require(canvas.onBeginTextEdit != nil)
        try #require(canvas.onContextMenu != nil)

        workspace.closeTab(figure, pane: 0)
        workspace.open(table, state: state)
        host.rootView = EditorRegistry.editor(for: table, project: project, workspace: workspace)
        host.layoutSubtreeIfNeeded()
        #expect(canvas.onBeginTextEdit == nil)
        #expect(canvas.onContextMenu == nil)
    }

    private final class MockContext: CanvasToolContext {
        let figureID: UUID
        var state: ProjectState
        var scene: Scene
        let selection = CanvasSelection()
        var dataRange: FigureDataRange?
        var editedElement: ElementRef?
        var lastHint = ""
        var overlayInvalidations = 0

        init(figureID: UUID, state: ProjectState) {
            self.figureID = figureID
            self.state = state
            self.scene = SceneBuilder.build(state.figures[figureID]!, data: state)
        }

        var figure: Figure? { state.figures[figureID] }
        var projectState: ProjectState { state }

        func performEdit(
            _ title: String, coalesceKey: String?, _ body: (inout ProjectState) throws -> Void
        ) {
            try? body(&state)
            if let fig = state.figures[figureID] {
                scene = SceneBuilder.build(fig, data: state)
            }
        }

        func beginTextEdit(for element: ElementRef) { editedElement = element }
        func setStatusHint(_ text: String) { lastHint = text }
        func invalidateOverlay() { overlayInvalidations += 1 }
    }

    private func makeFixture() throws -> (MockContext, UUID, UUID, UUID) {
        var state = ProjectState()
        let tid = try state.addTable(name: "T", rows: 5, columns: 2)
        state.tables[tid]?.columns[0].values = .number([1, 2, 3, 4, 5])
        state.tables[tid]?.columns[1].values = .number([2, 4, 6, 8, 10])
        let xID = try #require(state.tables[tid]?.columns[0].id)
        let yID = try #require(state.tables[tid]?.columns[1].id)

        let fid = try state.addFigure(name: "Fig")
        let lid = try #require(state.figures[fid]?.layers.first?.id)
        let sid = UUID()
        var s = Series(
            id: sid, label: "y", kind: .scatter,
            source: .columns(table: tid, x: xID, y: yID, xError: nil, yError: nil, extra: []))
        s.style.symbol.visible = true
        s.style.symbol.size = 6
        state.figures[fid]?.layers[0].series = [s]
        state.figures[fid]?.layers[0].bottom.autoRange = false
        state.figures[fid]?.layers[0].bottom.min = 0
        state.figures[fid]?.layers[0].bottom.max = 10
        state.figures[fid]?.layers[0].left.autoRange = false
        state.figures[fid]?.layers[0].left.min = 0
        state.figures[fid]?.layers[0].left.max = 10

        return (MockContext(figureID: fid, state: state), fid, lid, tid)
    }

    @Test func zoomToolUpdatesAxisRanges() throws {
        let (ctx, fid, _, _) = try makeFixture()
        let geom = try #require(ctx.scene.layers.first)
        let tool = ZoomTool(context: ctx)

        let p1 = CGPoint(x: geom.bottomMap.toPlot(2)!, y: geom.leftMap.toPlot(2)!)
        let p2 = CGPoint(x: geom.bottomMap.toPlot(6)!, y: geom.leftMap.toPlot(8)!)
        tool.mouseDown(CanvasEvent(point: p1))
        tool.mouseDragged(CanvasEvent(point: p2))
        #expect(!tool.overlay().isEmpty)
        tool.mouseUp(CanvasEvent(point: p2))

        let layer = try #require(ctx.state.figures[fid]?.layers.first)
        #expect(!layer.bottom.autoRange && abs(layer.bottom.min - 2) < 1e-6 && abs(layer.bottom.max - 6) < 1e-6)
        #expect(!layer.left.autoRange && abs(layer.left.min - 2) < 1e-6 && abs(layer.left.max - 8) < 1e-6)
    }

    @Test func panToolShiftsBothAxes() throws {
        let (ctx, fid, _, _) = try makeFixture()
        let geom = try #require(ctx.scene.layers.first)
        let tool = PanTool(context: ctx)

        let p1 = CGPoint(x: geom.plotRect.midX, y: geom.plotRect.midY)
        let p2 = CGPoint(x: p1.x + geom.plotRect.width * 0.1, y: p1.y + geom.plotRect.height * 0.2)
        tool.mouseDown(CanvasEvent(point: p1))
        tool.mouseDragged(CanvasEvent(point: p2))
        tool.mouseUp(CanvasEvent(point: p2))

        let layer = try #require(ctx.state.figures[fid]?.layers.first)
        #expect(abs(layer.bottom.min - (-1)) < 1e-6 && abs(layer.bottom.max - 9) < 1e-6)
        #expect(abs(layer.left.min - (-2)) < 1e-6 && abs(layer.left.max - 8) < 1e-6)
    }

    @Test func rangeToolSetsAndClearsDataRange() throws {
        let (ctx, _, lid, _) = try makeFixture()
        let geom = try #require(ctx.scene.layers.first)
        let tool = RangeTool(context: ctx)

        let p1 = CGPoint(x: geom.bottomMap.toPlot(1)!, y: geom.plotRect.midY)
        let p2 = CGPoint(x: geom.bottomMap.toPlot(4)!, y: geom.plotRect.midY)
        tool.mouseDown(CanvasEvent(point: p1))
        tool.mouseDragged(CanvasEvent(point: p2))
        tool.mouseUp(CanvasEvent(point: p2))

        let range = try #require(ctx.dataRange)
        #expect(range.layerID == lid)
        #expect(abs(range.minX - 1) < 1e-6 && abs(range.maxX - 4) < 1e-6)
        #expect(tool.overlay().count == 2)

        #expect(tool.keyDown(.escape))
        #expect(ctx.dataRange == nil)
    }

    @Test func dataReaderSnapsToNearestPointAndStepsWithArrows() throws {
        let (ctx, _, _, _) = try makeFixture()
        let geom = try #require(ctx.scene.layers.first)
        let tool = DataReaderTool(context: ctx)

        let nearRow2 = CGPoint(x: geom.bottomMap.toPlot(3)! + 2, y: geom.leftMap.toPlot(6)! - 1)
        tool.mouseDown(CanvasEvent(point: nearRow2))
        #expect(tool.current?.row == 2)
        #expect(tool.current?.dataX == 3 && tool.current?.dataY == 6)

        #expect(tool.keyDown(.rightArrow))
        #expect(tool.current?.row == 3 && tool.current?.dataX == 4)
        #expect(tool.keyDown(.leftArrow))
        #expect(tool.current?.row == 2)
    }

    @Test func pointerOptionDragMovesPointAndDeleteMasksRow() throws {
        let (ctx, _, _, tid) = try makeFixture()
        let geom = try #require(ctx.scene.layers.first)
        let tool = PointerTool(context: ctx)

        let ptRow1 = CGPoint(x: geom.bottomMap.toPlot(2)!, y: geom.leftMap.toPlot(4)!)
        let target = CGPoint(x: geom.bottomMap.toPlot(2.5)!, y: geom.leftMap.toPlot(7.5)!)
        tool.mouseDown(CanvasEvent(point: ptRow1, option: true))
        tool.mouseDragged(CanvasEvent(point: target, option: true))
        tool.mouseUp(CanvasEvent(point: target, option: true))

        if case .number(let xs) = ctx.state.tables[tid]!.columns[0].values,
            case .number(let ys) = ctx.state.tables[tid]!.columns[1].values
        {
            #expect(abs(xs[1] - 2.5) < 1e-6)
            #expect(abs(ys[1] - 7.5) < 1e-6)
        } else {
            Issue.record("Expected numeric columns")
        }

        // Delete masks the selected point's row.
        #expect(tool.keyDown(.delete))
        #expect(ctx.state.tables[tid]?.columns[1].masked.contains(1) == true)
    }

    @Test func secondaryAxisAssignmentMovesAndNavigatesPointsOnTheirOwnScales() throws {
        let (ctx, fid, lid, tid) = try makeFixture()
        let sid = try #require(ctx.figure?.layers.first?.series.first?.id)
        let model = ProjectModel(state: ctx.state)
        _ = model.perform("Assign Series Axes") {
            try $0.assignSeriesAxes(figure: fid, layer: lid, series: sid, x: .top, y: .right)
        }
        let assigned = try #require(model.state.figures[fid]?.layers.first)
        #expect(assigned.top.visible && assigned.right.visible)
        #expect(assigned.series.first?.xAxis == .top && assigned.series.first?.yAxis == .right)
        ctx.state = model.state
        ctx.scene = SceneBuilder.build(try #require(ctx.figure), data: ctx.state)
        model.undo()
        let restored = try #require(model.state.figures[fid]?.layers.first)
        #expect(!restored.top.visible && !restored.right.visible)
        #expect(restored.series.first?.xAxis == .bottom && restored.series.first?.yAxis == .left)

        let geometry = try #require(ctx.scene.layers.first)
        let point = try CGPoint(x: #require(geometry.topMap.toPlot(2)), y: #require(geometry.rightMap.toPlot(4)))
        let target = try CGPoint(x: #require(geometry.topMap.toPlot(2.5)), y: #require(geometry.rightMap.toPlot(5)))
        let pointer = PointerTool(context: ctx)
        pointer.mouseDown(CanvasEvent(point: point, option: true))
        pointer.mouseDragged(CanvasEvent(point: target, option: true))
        pointer.mouseUp(CanvasEvent(point: target, option: true))
        #expect(ctx.state.tables[tid]?.columns[0].values == .number([1, 2.5, 3, 4, 5]))
        #expect(ctx.state.tables[tid]?.columns[1].values == .number([2, 5, 6, 8, 10]))

        let zoom = ZoomTool(context: ctx)
        zoom.mouseDown(CanvasEvent(point: point))
        zoom.mouseUp(CanvasEvent(point: target))
        let zoomed = try #require(ctx.figure?.layers.first)
        #expect(!zoomed.top.autoRange && abs(zoomed.top.max - 2.5) < 1e-6)
        #expect(!zoomed.right.autoRange && abs(zoomed.right.max - 5) < 1e-6)

        let plot = try #require(ctx.scene.layers.first).plotRect
        let pan = PanTool(context: ctx)
        let start = CGPoint(x: plot.midX, y: plot.midY)
        let end = CGPoint(x: start.x + plot.width / 10, y: start.y + plot.height / 10)
        pan.mouseDown(CanvasEvent(point: start))
        pan.mouseDragged(CanvasEvent(point: end))
        pan.mouseUp(CanvasEvent(point: end))
        let panned = try #require(ctx.figure?.layers.first)
        #expect(abs(panned.top.max - 2.45) < 1e-6)
        #expect(abs(panned.right.max - 4.9) < 1e-6)
    }

    @Test func textAndArrowToolsAddAnnotationsAndBreadcrumbsReflectSelection() throws {
        let (ctx, fid, lid, _) = try makeFixture()
        let geom = try #require(ctx.scene.layers.first)

        let textTool = TextTool(context: ctx)
        textTool.mouseDown(CanvasEvent(point: CGPoint(x: geom.plotRect.midX, y: geom.plotRect.midY)))
        #expect(ctx.state.figures[fid]?.layers[0].annotations.count == 1)
        #expect(ctx.editedElement != nil)
        #expect(ctx.selection.scope == .text)

        let arrowTool = LineAnnotationTool(arrowHead: true, context: ctx)
        arrowTool.mouseDown(CanvasEvent(point: CGPoint(x: geom.plotRect.minX + 10, y: geom.plotRect.minY + 10)))
        arrowTool.mouseUp(CanvasEvent(point: CGPoint(x: geom.plotRect.minX + 60, y: geom.plotRect.minY + 60)))
        #expect(ctx.state.figures[fid]?.layers[0].annotations.count == 2)

        let crumbs = ctx.selection.breadcrumbs(in: ctx.state.figures[fid]!)
        #expect(crumbs.map(\.title) == ["Figure", "Layer 1", "Annotation"])
        _ = lid
    }
}

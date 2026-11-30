import DavisCore
import DavisNumerics
import DavisPlot
@testable import DavisUI
import Foundation
import Testing

@Suite("FigureInspectorTests")
struct FigureInspectorTests {
    @Test func majorTickStepCommitIsOneUndoableAxisEdit() throws {
        var state = ProjectState()
        let figureID = try state.addFigure(name: "Tick steps")
        let layerID = try #require(state.figures[figureID]?.layers.first?.id)
        try state.updateAxis(figure: figureID, layer: layerID, position: .bottom) {
            $0.autoRange = false
            $0.max = 12
            $0.majorStep = 3
        }
        let model = ProjectModel(state: state)

        func inspector() throws -> AxisTickInspector {
            let axis = try #require(model.state.figures[figureID]?.layers.first?.bottom)
            return AxisTickInspector(axis: axis, project: model, figureID: figureID, layerID: layerID, edge: .bottom)
        }

        func majorTicks() throws -> [Double] {
            let axis = try inspector().axis
            return AxisTicks.resolve(axis: axis, min: axis.min, max: axis.max, fontSize: 10, fontFamily: "Helvetica Neue").major
        }

        try inspector().commitMajorStep("4")
        #expect(try majorTicks() == [0, 4, 8, 12])
        try inspector().commitMajorStep("4")
        try inspector().commitMajorStep("-1")
        model.undo()
        #expect(try inspector().axis.majorStep == 3)
        #expect(try majorTicks() == [0, 3, 6, 9, 12])
        #expect(!model.canUndo)
        model.redo()
        #expect(try inspector().axis.majorStep == 4)
        try inspector().commitMajorStep("0")
        #expect(try inspector().axis.majorStep == nil)
    }

    @Test func addingSeriesToNewLayerUsesSeparateAxes() throws {
        let doc = SnapshotScenes.figureS03Document(includeQuadraticFit: false)
        guard case .figure(let figureID) = doc.workspace.activeItem else { throw EditError("Missing figure.") }
        let original = try #require(doc.project.state.figures[figureID])
        let first = try #require(original.layers.first)
        let context = CommandContext(project: doc.project, workspace: doc.workspace, window: nil)
        _ = CommandRegistry.run("figure.addLayer", registry: .standard, context: context)
        let second = try #require(doc.project.state.figures[figureID]?.layers.last)
        #expect(second.id != first.id)
        var series = try #require(first.series.first)
        series.id = UUID()
        try doc.project.perform("Add Series") { state in
            try state.addSeries(figure: figureID, layer: second.id, series: series)
        }.get()
        let figure = try #require(doc.project.state.figures[figureID])
        let scene = SceneBuilder.build(figure, data: doc.project.state)
        let left = try #require(scene.layers.first)
        let right = try #require(scene.layers.last)
        #expect(left.frameRect.maxX < right.frameRect.minX)
        #expect(!left.plotRect.intersects(right.plotRect))
        for layer in [first.id, second.id] {
            #expect(scene.items.contains { $0.element == .tickLabels(layer: layer, position: .bottom) })
            #expect(scene.items.contains { $0.element == .tickLabels(layer: layer, position: .left) })
        }
        doc.project.undo()
        doc.project.undo()
        #expect(doc.project.state.figures[figureID] == original)
    }

    @Test func functionCurveDraftValidatesAndPreservesAllSourceKinds() throws {
        let sources: [FunctionSource] = [
            .cartesian(expression: "1/x", from: -1, to: 1, points: 3),
            .parametric(x: "cos(t)", y: "sin(t)", from: 0, to: 2 * .pi, points: 200),
            .polar(r: "2", theta: "", from: 0, to: .pi, points: 3),
        ]
        for source in sources {
            let result = try FunctionCurveDraft(source).source()
            #expect(result == source)
            let series = PlotFactory.functionSeries(result, label: "Theory", index: 1, theme: .modern)
            #expect(series.kind == .line)
            #expect(series.label == "Theory")
            #expect(series.source == .function(result))
            #expect(!series.style.symbol.visible)
        }
        var draft = FunctionCurveDraft()
        draft.cartesian = "sin(unknown)"
        #expect(throws: (any Error).self) { try draft.source() }
        draft = FunctionCurveDraft(sources[2])
        draft.theta = "sin("
        #expect(throws: (any Error).self) { try draft.source() }
        draft.theta = "t"
        draft.points = "10001"
        #expect(throws: EditError.self) { try draft.source() }
        draft.points = "200"
        draft.to = "-1"
        #expect(throws: EditError.self) { try draft.source() }
    }

    @Test func seriesPickerBindsExplicitColumnsAndRoleChangesDoNotRewriteThem() throws {
        var state = ProjectState()
        let tableID = try state.addTable(name: "Run 2", rows: 3, columns: 4)
        try state.setColumnRole(table: tableID, column: 0, role: .x)
        try state.setColumnRole(table: tableID, column: 1, role: .y)
        let table = try #require(state.tables[tableID])
        let ids = table.columns.map(\.id)
        var draft = SeriesDataDraft(table: table)
        draft.kind = .scatter
        draft.xError = ids[2]
        draft.yError = ids[3]
        let series = try #require(draft.makeSeries(table: table, editing: nil, index: 0, theme: .plain))
        #expect(series.source == .columns(table: tableID, x: ids[0], y: ids[1], xError: ids[2], yError: ids[3], extra: []))
        #expect(!series.style.line.visible)
        #expect(series.style.errorBars.plus && series.style.errorBars.minus)

        let figureID = try state.addFigure(name: "Comparison")
        let layerID = try #require(state.figures[figureID]?.layers.first?.id)
        try state.addSeries(figure: figureID, layer: layerID, series: series)
        try state.setColumnRole(table: tableID, column: 1, role: .yError)
        #expect(state.figures[figureID]?.layers.first?.series == [series])

        draft.xError = UUID()
        #expect(draft.makeSeries(table: table, editing: series, index: 0, theme: .plain) == nil)
    }

    @Test func inspectorEditsUndoCleanly() throws {
        let model = ProjectModel()
        var fid = UUID()
        var lid = UUID()
        let sid = UUID()
        _ = model.perform("Setup") { state in
            let tid = try state.addTable(name: "T", rows: 3, columns: 2)
            state.tables[tid]?.columns[0].values = .number([1, 2, 3])
            state.tables[tid]?.columns[1].values = .number([4, 5, 6])
            fid = try state.addFigure(name: "Fig")
            lid = state.figures[fid]!.layers[0].id
            let s = Series(
                id: sid, label: "y", kind: .line,
                source: .columns(
                    table: tid, x: state.tables[tid]!.columns[0].id,
                    y: state.tables[tid]!.columns[1].id, xError: nil, yError: nil, extra: []))
            try state.addSeries(figure: fid, layer: lid, series: s)
        }

        // Update series and axis via edits, then undo both.
        _ = model.perform("Change Line Width") { state in
            try state.updateSeries(figure: fid, series: sid) {
                $0.style.line.width = 3.5
            }
        }
        #expect(model.state.figures[fid]?.layers[0].series[0].style.line.width == 3.5)

        _ = model.perform("Edit Axis Title") { state in
            try state.updateAxis(figure: fid, layer: lid, position: HorizontalAxis.bottom) {
                $0.title = "Time (s)"
            }
        }
        #expect(model.state.figures[fid]?.layers[0].bottom.title == "Time (s)")

        model.session.undo()
        #expect(model.state.figures[fid]?.layers[0].bottom.title == "")
        model.session.undo()
        #expect(model.state.figures[fid]?.layers[0].series[0].style.line.width != 3.5)
    }

    @Test func histogramInspectorAcceptsOnlySafeManualBins() throws {
        var draft = HistogramBinsDraft(HistogramOptions())
        draft.begin = -5
        draft.end = 10
        draft.width = 3
        let chosen = try #require(draft.options)
        #expect(!chosen.automatic)
        #expect(chosen.begin == -5)
        #expect(chosen.end == 10)
        #expect(chosen.binSize == 3)
        draft.width = .leastNonzeroMagnitude
        #expect(draft.options == nil)
        draft.width = .nan
        #expect(draft.options == nil)
        draft.width = 3
        draft.end = draft.begin
        #expect(draft.options == nil)
    }

    @Test func galleryMappingSentenceMatchesPart1RoleCases() throws {
        var state = ProjectState()
        let tid = try state.addTable(name: "S03", rows: 3, columns: 4)
        try state.setColumnName(table: tid, column: 0, name: "x")
        try state.setColumnRole(table: tid, column: 0, role: .x)
        try state.setColumnName(table: tid, column: 1, name: "y")
        try state.setColumnRole(table: tid, column: 1, role: .y)
        try state.setColumnName(table: tid, column: 2, name: "dx")
        try state.setColumnRole(table: tid, column: 2, role: .xError)
        try state.setColumnName(table: tid, column: 3, name: "dy")
        try state.setColumnRole(table: tid, column: 3, role: .yError)

        let table = try #require(state.tables[tid])
        let view = PlotGalleryView(table: table, selectedColumns: [1], onPick: { _ in })
        #expect(view.mappingSentence.contains("x"))
        #expect(view.mappingSentence.contains("y"))
    }

    @Test func arrangeFourLayersTwoByTwoGivesFourEqualFramesWithGap() throws {
        var fig = Figure(id: UUID(), name: "Panels")
        LayerArrange.apply(.grid2x2, to: &fig, gap: 0.04)
        #expect(fig.layers.count == 4)

        let w = (1.0 - 0.04) / 2.0
        let h = (1.0 - 0.04) / 2.0
        for layer in fig.layers {
            #expect(abs(layer.frame.width - w) < 1e-9)
            #expect(abs(layer.frame.height - h) < 1e-9)
        }
        // Horizontal and vertical gaps between adjacent panels equal 0.04.
        #expect(abs((fig.layers[1].frame.x - (fig.layers[0].frame.x + w)) - 0.04) < 1e-9)
        #expect(abs((fig.layers[0].frame.y - (fig.layers[2].frame.y + h)) - 0.04) < 1e-9)
    }
}

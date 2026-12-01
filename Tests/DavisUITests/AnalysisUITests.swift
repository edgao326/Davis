import DavisCore
import DavisNumerics
import DavisPlot
import Foundation
import Testing

@testable import DavisUI

@Suite("AnalysisUITests")
struct AnalysisUITests {
    private func makeGaussModel() throws -> (ProjectModel, WorkspaceModel, UUID, DataRange, UUID) {
        let d = ReferenceData.D_gauss()
        let project = ProjectModel()
        let workspace = WorkspaceModel()
        var tid = UUID()
        var fid = UUID()
        _ = project.perform("Setup") { state in
            tid = try state.addTable(name: "Table1", rows: d.x.count, columns: 2)
            try state.setColumnName(table: tid, column: 0, name: "x")
            try state.setColumnRole(table: tid, column: 0, role: .x)
            try state.setValues(table: tid, column: 0, values: d.x)
            try state.setColumnName(table: tid, column: 1, name: "signal")
            try state.setColumnRole(table: tid, column: 1, role: .y)
            try state.setValues(table: tid, column: 1, values: d.y)
            fid = try state.addFigure(name: "Graph1")
            let table = state.tables[tid]!
            let s = Series(
                id: UUID(), label: "signal", kind: .scatter,
                source: .columns(
                    table: tid, x: table.columns[0].id, y: table.columns[1].id,
                    xError: nil, yError: nil, extra: []))
            try state.addSeries(figure: fid, layer: state.figures[fid]!.layers[0].id, series: s)
        }
        let table = try #require(project.state.tables[tid])
        let range = DataRange(table: tid, x: table.columns[0].id, y: table.columns[1].id)
        workspace.panes = [WorkspaceState.Pane(tabs: [.figure(fid)], activeTab: .figure(fid))]
        workspace.focusedPane = 0
        return (project, workspace, tid, range, fid)
    }

    @Test func draftCommitUpdateRevertAndPreviewDoNotMutateState() throws {
        let (project, workspace, _, range, fid) = try makeGaussModel()
        let specs: [(String, DerivationSpec)] = [
            ("Linear fit", .fit(FitSpec(input: range, model: .linear))),
            ("Smooth", .smooth(SmoothSpec(input: range, method: .movingAverage(points: 5)))),
            ("FFT filter", .fftFilter(FFTFilterSpec(input: range, kind: .low, f1: 0.2))),
            ("FFT", .fft(FFTSpec(table: range.table, real: range.y, x: range.x))),
            ("Interpolate", .interpolate(InterpolateSpec(input: range, method: .linear, from: -5, to: 5, points: 20))),
            ("Integrate", .integrate(IntegrateSpec(input: range, method: .linear))),
            ("Differentiate", .differentiate(DifferentiateSpec(input: range))),
            ("Correlate", .correlate(CorrelateSpec(table: range.table, x: range.y))),
            ("Statistics", .statistics(StatisticsSpec(table: range.table, columns: [range.y]))),
        ]

        for (title, spec) in specs {
            let draft = AnalysisDraft(name: title, spec: spec, targetFigureID: fid)

            // Preview must not mutate project state.
            let revBefore = project.revision
            let countBefore = project.state.derivations.count
            _ = draft.computePreview(in: project.state)
            #expect(project.revision == revBefore)
            #expect(project.state.derivations.count == countBefore)

            // First commit creates one derivation.
            let id = try #require(draft.commit(into: project, workspace: workspace))
            #expect(project.state.derivations.count == countBefore + 1)
            #expect(project.state.derivations[id]?.spec == spec)

            // Second commit updates in place (no duplicate derivation).
            draft.commit(into: project, workspace: workspace)
            #expect(project.state.derivations.count == countBefore + 1)

            // Revert restores committed name and spec.
            let committedName = project.state.derivations[id]?.name
            draft.name = "Modified"
            draft.revert(from: project.state)
            #expect(draft.name == committedName)
            #expect(draft.spec == spec)
        }
    }

    @Test func explicitFitRunsOnceWhileAutomaticUpdatesAreOff() throws {
        let (project, workspace, table, range, _) = try makeGaussModel()
        let draft = AnalysisDraft(name: "Linear fit", spec: .fit(FitSpec(input: range, model: .linear)))
        let id = try #require(draft.commit(into: project, workspace: workspace))
        let live = try #require(project.state.derivations[id])

        draft.live = false
        #expect(draft.commit(into: project, workspace: workspace) == id)
        let paused = try #require(project.state.derivations[id])
        #expect(project.state.analysisState(of: id) == .paused)
        #expect(paused.runRevision == live.runRevision + 1)
        #expect(paused.inputRevisions == live.inputRevisions)

        let x = ReferenceData.D_gauss().x
        try project.perform("Edit input") { state in
            try state.setValues(table: table, column: 1, values: x.map { 1 + 2 * $0 })
        }.get()
        #expect(project.state.analysisState(of: id) == .stale)
        #expect(project.state.derivations[id]?.result == paused.result)
        let beforeRefit = project.state

        #expect(draft.commit(into: project, workspace: workspace) == id)
        let refit = try #require(project.state.derivations[id])
        #expect(project.state.analysisState(of: id) == .paused)
        #expect(refit.runRevision == paused.runRevision + 1)
        #expect(refit.inputRevisions[range.y] != paused.inputRevisions[range.y])
        let slope = try #require(refit.result?.parameters.first?.value)
        #expect(abs(slope - 2) < 0.01)
        let afterRefit = project.state

        project.undo()
        #expect(project.state == beforeRefit)
        project.redo()
        #expect(project.state == afterRefit)
    }

    @Test func customFitParameterDetectionMatchesSpec() {
        let params = AnalysisDraft.detectParameters(in: "y0 + A*exp(-x/t)")
        #expect(params == ["y0", "A", "t"])
    }

    @Test func linkedErrorsReachPlotAndWeightedFit() throws {
        let project = ProjectModel()
        let workspace = WorkspaceModel()
        var tableID = UUID()
        let setup = project.perform("Set up linked errors") { state in
            tableID = try state.addTable(name: "Weights", rows: 4, columns: 5)
            for (index, role) in [ColumnRole.yError, .x, .y, .y, .xError].enumerated() {
                try state.setColumnRole(table: tableID, column: index, role: role)
            }
            let table = state.tables[tableID]!
            try state.setColumnErrorTarget(table: tableID, column: 0, target: table.columns[2].id)
            try state.setColumnErrorTarget(table: tableID, column: 4, target: table.columns[1].id)
            try state.setValues(table: tableID, column: 0, values: [1, 1, 1, 1_000])
            try state.setValues(table: tableID, column: 1, values: [0, 1, 2, 3])
            try state.setValues(table: tableID, column: 2, values: [1, 3, 5, 100])
            try state.setValues(table: tableID, column: 4, values: [0.1, 0.1, 0.1, 0.1])
        }
        try setup.get()
        let table = try #require(project.state.tables[tableID])
        let ids = table.columns.map(\.id)
        let plots = PlotFactory.series(kind: .scatter, table: table, columns: [ids[2], ids[3]])
        #expect(plots.map(\.source) == [
            .columns(table: tableID, x: ids[1], y: ids[2], xError: ids[4], yError: ids[0], extra: []),
            .columns(table: tableID, x: ids[1], y: ids[3], xError: ids[4], yError: nil, extra: []),
        ])
        workspace.panes = [.init(tabs: [.table(tableID)], activeTab: .table(tableID))]
        let context = CommandContext(project: project, workspace: workspace, window: nil)
        CommandDefinitions.runQuickFit(model: .linear, context: context)
        let draft = try #require(workspace.analysisDraft)
        guard case .fit(let fit) = draft.spec else {
            Issue.record("Expected a fit")
            return
        }
        #expect(fit.input.yError == ids[0])
        #expect(fit.weighting == .yError)
        let result = try #require(draft.lastResult)
        #expect(result.parameters.count == 2)
        #expect(abs(result.parameters[0].value - 2) < 0.01)
        #expect(abs(result.parameters[1].value - 1) < 0.01)
    }

    @Test func quickGaussianFitOnDGaussProducesReferenceParameters() throws {
        let (project, workspace, _, _, fid) = try makeGaussModel()
        let ctx = CommandContext(project: project, workspace: workspace, window: nil)
        CommandDefinitions.runQuickFit(model: .gauss, context: ctx)

        let draft = try #require(workspace.analysisDraft)
        let result = try #require(draft.lastResult)
        #expect(result.parameters.count == 4)
        // Reference D_gauss: y0≈1.0, A≈10.0, xc≈0.5, w≈1.5
        #expect(abs(result.parameters[0].value - 1.0) < 0.1)
        #expect(abs(result.parameters[1].value - 10.0) < 0.5)
        #expect(abs(result.parameters[2].value - 0.5) < 0.1)
        #expect(abs(result.parameters[3].value - 1.5) < 0.15)
        // Curve added to figure
        #expect((project.state.figures[fid]?.layers[0].series.count ?? 0) == 2)
    }

    @Test func linearFitOnSelectedScatterPointKeepsErrorBarsAndUsesThatLayerAndAxes() throws {
        let (project, workspace, _, _, fid) = try makeGaussModel()
        var scatterID = UUID()
        let setup = project.perform("Add weighted scatter") { state in
            let tid = try state.addTable(name: "Weights", rows: 5, columns: 4)
            try state.setValues(table: tid, column: 0, values: [0, 1, 2, 3, 4])
            try state.setValues(table: tid, column: 1, values: [1, 3, 5, 100, 900])
            try state.setValues(table: tid, column: 2, values: [0.1, 0.1, 0.1, 0.1, 0.1])
            try state.setValues(table: tid, column: 3, values: [1, 1, 1, 1_000, 1])
            let ids = try #require(state.tables[tid]).columns.map(\.id)
            try state.addLayer(figure: fid)
            let lid = try #require(state.figures[fid]?.layers.last).id
            try state.updateAxis(figure: fid, layer: lid, edge: .top) { $0.visible = true }
            try state.updateAxis(figure: fid, layer: lid, edge: .right) { $0.visible = true }
            var scatter = Series(
                id: UUID(), label: "Weighted data", kind: .scatter,
                source: .columns(table: tid, x: ids[0], y: ids[1], xError: ids[2], yError: ids[3], extra: []))
            scatterID = scatter.id
            scatter.rows = 0..<4
            scatter.xAxis = .top
            scatter.yAxis = .right
            try state.addSeries(figure: fid, layer: lid, series: scatter)
        }
        try setup.get()
        let firstLayer = try #require(project.state.figures[fid]?.layers.first)
        let target = try #require(project.state.figures[fid]?.layers.last)
        let scatter = try #require(target.series.first)
        workspace.figureSelection = .point(layer: target.id, series: scatterID, row: 1)
        let ctx = CommandContext(project: project, workspace: workspace, window: nil)

        #expect(CommandRegistry.run("figure.addLinearFit", registry: .standard, context: ctx))
        let draft = try #require(workspace.analysisDraft)
        guard case .fit(let fit) = draft.spec else {
            Issue.record("Expected a fit")
            return
        }
        #expect(fit.model == .linear)
        #expect(fit.weighting == .yError)
        #expect(fit.input.rows == scatter.rows)
        let result = try #require(draft.lastResult)
        #expect(abs(result.parameters[0].value - 2) < 0.01)
        #expect(abs(result.parameters[1].value - 1) < 0.01)
        #expect(workspace.inspectorVisible && workspace.inspectorTab == "Analysis")

        let figure = try #require(project.state.figures[fid])
        #expect(figure.layers.first == firstLayer)
        let layer = try #require(figure.layers.last)
        #expect(layer.series.map(\.kind) == [.scatter, .line])
        #expect(layer.series.first == scatter)
        let line = try #require(layer.series.last)
        #expect(line.xAxis == scatter.xAxis && line.yAxis == scatter.yAxis)
        #expect(!line.style.symbol.visible)
        let data = SeriesGeometry.extractXY(scatter, data: project.state).compactMap { $0 }
        #expect(data.compactMap(\.xErr) == [0.1, 0.1, 0.1, 0.1])
        #expect(data.compactMap(\.yErr) == [1, 1, 1, 1_000])
        let scene = SceneBuilder.build(figure, data: project.state)
        #expect(scene.items.contains { $0.element == .series(layer: target.id, id: line.id) })

        let derivationID = try #require(draft.derivationID)
        let derivation = try #require(project.state.derivations[derivationID])
        AnalysisDraft.from(derivation: derivation, targetFigureID: fid).commit(into: project, workspace: workspace)
        #expect(project.state.figures[fid]?.layers.map(\.series) == figure.layers.map(\.series))
    }

    @Test func decayShortcutPlotsTheSelectedColumnsAndFitsWithLinkedErrors() throws {
        let sample = try #require(SampleBuilder.build(id: "exponential-decay"))
        var state = sample.state
        let table = try #require(state.tables.values.first { $0.name == "Decay" })
        let errorIndex = table.columns.count
        let errorID = try state.addColumn(table: table.id, name: "yErr")
        try state.setColumnRole(table: table.id, column: errorIndex, role: .yError)
        try state.setColumnErrorTarget(table: table.id, column: errorIndex, target: table.columns[1].id)
        let errors = (0..<table.rowCount).map { 0.15 + 0.025 * Double($0 % 5) }
        try state.setValues(table: table.id, column: errorIndex, values: errors)

        let document = DavisDocument(state: state, workspace: WorkspaceState())
        let workspace = document.workspace
        workspace.open(.table(table.id), state: state)
        let context = CommandContext(project: document.project, workspace: workspace, window: nil)
        #expect(!CommandDefinitions.canPlotAndFitDecay(context))
        workspace.tableSelection = .columns([0, 1], active: 1)
        #expect(CommandDefinitions.canPlotAndFitDecay(context))
        CommandDefinitions.plotAndFitDecay(context)

        let item = try #require(workspace.activeItem)
        let figure = try #require(document.project.state.figures[item.id])
        let layer = try #require(figure.layers.first)
        #expect(layer.bottom.title == "t")
        #expect(layer.left.title == "signal")
        #expect(layer.series.map(\.kind) == [.scatter, .line])
        let scatter = try #require(layer.series.first)
        #expect(SeriesGeometry.extractXY(scatter, data: document.project.state).compactMap { $0?.yErr } == errors)

        let draft = try #require(workspace.analysisDraft)
        guard case .fit(let fit) = draft.spec else {
            Issue.record("Expected an exponential fit")
            return
        }
        #expect(fit.input.yError == errorID)
        #expect(fit.weighting == .yError)
        let result = try #require(draft.lastResult)
        #expect(result.parameters.count == 3)
        #expect(result.parameters.allSatisfy { $0.value.isFinite && $0.error.isFinite && $0.error > 0 })
        #expect(workspace.inspectorVisible && workspace.inspectorTab == "Analysis")
    }

    @Test func allSciDAVisFitCommandsRunFromSelectedData() throws {
        StandInEditors.register()
        #expect(EditorRegistry.registration(for: .table(UUID()))?.inspectorTabs == ["Format", "Analysis"])
        #expect(FitParameterTable.parameterNames(for: .linear) == ["A", "B"])
        #expect(FitParameterTable.formulaText(for: .linear) == "A·x + B")

        let (project, workspace, _, _, fid) = try makeGaussModel()
        let ctx = CommandContext(project: project, workspace: workspace, window: nil)

        // Quick Fit commands commit immediately and add a fit curve.
        let quickIDs = [
            "analysis.quickFit.linear",
            "analysis.quickFit.poly",
            "analysis.quickFit.expDecay",
            "analysis.quickFit.expDecay2",
            "analysis.quickFit.expDecay3",
            "analysis.quickFit.expGrowth",
            "analysis.quickFit.boltzmann",
            "analysis.quickFit.gauss",
            "analysis.quickFit.gaussAmp",
            "analysis.quickFit.lorentz",
        ]
        for id in quickIDs {
            let ran = CommandRegistry.run(id, registry: .standard, context: ctx)
            #expect(ran, Comment(rawValue: id))
            let draft = try #require(workspace.analysisDraft, Comment(rawValue: id))
            #expect(draft.derivationID != nil, Comment(rawValue: id))
            #expect(workspace.inspectorVisible && workspace.inspectorTab == "Analysis")
        }
        // At least the linear, polynomial, gaussian, and lorentzian fits converged and added curves.
        #expect((project.state.figures[fid]?.layers[0].series.count ?? 0) >= 5)

        // Fit Wizard opens an uncommitted draft with the Analysis tab visible.
        let countBefore = project.state.derivations.count
        #expect(CommandRegistry.run("analysis.fit.wizard", registry: .standard, context: ctx))
        let wizardDraft = try #require(workspace.analysisDraft)
        #expect(wizardDraft.derivationID == nil)
        #expect(project.state.derivations.count == countBefore)
        #expect(workspace.inspectorVisible && workspace.inspectorTab == "Analysis")
    }
}

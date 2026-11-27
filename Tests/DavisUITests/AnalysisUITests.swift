import DavisCore
import DavisNumerics
import DavisUI
import Foundation
import Testing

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
}

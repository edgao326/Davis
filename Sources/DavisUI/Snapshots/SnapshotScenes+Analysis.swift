import DavisCore
import DavisNumerics
import DavisPlot
import Foundation
import SwiftUI

extension SnapshotScenes {
    /// `analysis-gauss`: Gaussian fit on `D_gauss`, matching `docs/mockups/02-analysis.png`.
    public static func analysisGaussSnapshotView() -> some View {
        let d = ReferenceData.D_gauss()
        var state = ProjectState()
        let tid = (try? state.addTable(name: "Table1", rows: d.x.count, columns: 2)) ?? UUID()
        _ = try? state.setColumnName(table: tid, column: 0, name: "x")
        _ = try? state.setColumnRole(table: tid, column: 0, role: .x)
        _ = try? state.setValues(table: tid, column: 0, values: d.x)
        _ = try? state.setColumnName(table: tid, column: 1, name: "signal")
        _ = try? state.setColumnRole(table: tid, column: 1, role: .y)
        _ = try? state.setValues(table: tid, column: 1, values: d.y)

        let table = state.tables[tid]!
        let xID = table.columns[0].id
        let yID = table.columns[1].id

        let fid = (try? state.addFigure(name: "Graph1")) ?? UUID()
        var scatter = Series(
            id: UUID(), label: "signal", kind: .scatter,
            source: .columns(table: tid, x: xID, y: yID, xError: nil, yError: nil, extra: []))
        scatter.style.symbol.visible = true
        scatter.style.symbol.shape = .circle
        scatter.style.symbol.size = FigureTheme.plain.symbolSize
        scatter.style.symbol.fill = FigureTheme.plain.seriesColors[0]
        if var fig = state.figures[fid] {
            fig.layers[0].bottom.title = "x"
            fig.layers[0].left.title = "Signal (a.u.)"
            fig.layers[0].series = [scatter]
            fig.revision &+= 1
            state.figures[fid] = fig
        }

        let doc = DavisDocument(state: state, workspace: WorkspaceState())
        doc.workspace.panes = [WorkspaceState.Pane(tabs: [.figure(fid)], activeTab: .figure(fid))]
        doc.workspace.focusedPane = 0
        doc.workspace.selection = .figure(fid)
        doc.workspace.inspectorVisible = true
        doc.workspace.inspectorTab = "Analysis"

        let ctx = CommandContext(project: doc.project, workspace: doc.workspace, window: nil)
        CommandDefinitions.runQuickFit(model: .gauss, context: ctx)

        return HStack(spacing: 0) {
            FigureEditorView(figureID: fid, workspace: doc.workspace, project: doc.project)
            Divider()
            InspectorHost(workspace: doc.workspace, project: doc.project)
                .frame(width: 280)
                .background(DS.windowBackground)
        }
        .frame(width: 1080, height: 720)
    }

    public static func analysisCustomFitSnapshotView() -> some View {
        analysisDraftSnapshotView(
            name: "Custom fit",
            specBuilder: { range in
                var fit = FitSpec(
                    input: range,
                    model: .custom(expression: "y0 + A*exp(-x/t)", parameters: ["y0", "A", "t"]))
                fit.initial = [1.0, 5.0, 2.0]
                return .fit(fit)
            })
    }

    public static func analysisMultipeakSnapshotView() -> some View {
        analysisDraftSnapshotView(
            name: "Multi-peak Gaussian fit (2 peaks)",
            specBuilder: { range in
                var fit = FitSpec(input: range, model: .multiGauss(peaks: 2))
                fit.centres = [-1.5, 1.5]
                return .fit(fit)
            })
    }

    public static func analysisFFTFilterSnapshotView() -> some View {
        analysisDraftSnapshotView(
            name: "FFT filter",
            specBuilder: { range in
                .fftFilter(FFTFilterSpec(input: range, kind: .bandPass, f1: 0.05, f2: 0.25, keepDC: true))
            })
    }

    public static func resultsFitCardSnapshotView() -> some View {
        let d = ReferenceData.D_gauss()
        var state = ProjectState()
        let tid = (try? state.addTable(name: "Table1", rows: d.x.count, columns: 2)) ?? UUID()
        _ = try? state.setColumnName(table: tid, column: 0, name: "x")
        _ = try? state.setColumnRole(table: tid, column: 0, role: .x)
        _ = try? state.setValues(table: tid, column: 0, values: d.x)
        _ = try? state.setColumnName(table: tid, column: 1, name: "signal")
        _ = try? state.setColumnRole(table: tid, column: 1, role: .y)
        _ = try? state.setValues(table: tid, column: 1, values: d.y)
        let table = state.tables[tid]!
        let range = DataRange(table: tid, x: table.columns[0].id, y: table.columns[1].id)
        let doc = DavisDocument(state: state, workspace: WorkspaceState())
        let draft = AnalysisDraft(name: "Gaussian fit", spec: .fit(FitSpec(input: range, model: .gauss)))
        draft.commit(into: doc.project, workspace: doc.workspace)
        doc.workspace.panelVisible = true
        return PanelView(workspace: doc.workspace, project: doc.project)
            .frame(width: 720, height: 220)
            .background(DS.windowBackground)
    }

    private static func analysisDraftSnapshotView(
        name: String, specBuilder: (DataRange) -> DerivationSpec
    ) -> some View {
        let d = ReferenceData.D_gauss()
        var state = ProjectState()
        let tid = (try? state.addTable(name: "Table1", rows: d.x.count, columns: 2)) ?? UUID()
        _ = try? state.setColumnName(table: tid, column: 0, name: "x")
        _ = try? state.setColumnRole(table: tid, column: 0, role: .x)
        _ = try? state.setValues(table: tid, column: 0, values: d.x)
        _ = try? state.setColumnName(table: tid, column: 1, name: "signal")
        _ = try? state.setColumnRole(table: tid, column: 1, role: .y)
        _ = try? state.setValues(table: tid, column: 1, values: d.y)
        let table = state.tables[tid]!
        let range = DataRange(table: tid, x: table.columns[0].id, y: table.columns[1].id)
        let fid = (try? state.addFigure(name: "Graph1")) ?? UUID()
        let doc = DavisDocument(state: state, workspace: WorkspaceState())
        doc.workspace.panes = [WorkspaceState.Pane(tabs: [.figure(fid)], activeTab: .figure(fid))]
        doc.workspace.focusedPane = 0
        doc.workspace.selection = .figure(fid)
        doc.workspace.inspectorVisible = true
        doc.workspace.inspectorTab = "Analysis"
        doc.workspace.presentAnalysis(AnalysisDraft(
            name: name, spec: specBuilder(range), targetFigureID: fid))
        return InspectorHost(workspace: doc.workspace, project: doc.project)
            .frame(width: 300, height: 620)
            .background(DS.windowBackground)
    }
}

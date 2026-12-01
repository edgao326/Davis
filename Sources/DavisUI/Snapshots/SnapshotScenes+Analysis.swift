import DavisCore
import DavisNumerics
import DavisPlot
import Foundation
import SwiftUI

extension SnapshotScenes {
    static let analysisSceneNames = [
        "analysis-gauss", "analysis-custom-fit", "analysis-multipeak", "analysis-fft-filter",
        "analysis-fit-settings", "analysis-fit-diagnostics", "analysis-fit-failed", "results-fit-card",
    ]

    static func analysisScene(_ name: String) -> (AnyView, CGSize)? {
        switch name {
        case "analysis-gauss": return (AnyView(analysisGaussSnapshotView()), CGSize(width: 1080, height: 720))
        case "analysis-custom-fit": return (AnyView(analysisCustomFitSnapshotView()), CGSize(width: 300, height: 620))
        case "analysis-multipeak": return (AnyView(analysisMultipeakSnapshotView()), CGSize(width: 300, height: 620))
        case "analysis-fft-filter": return (AnyView(analysisFFTFilterSnapshotView()), CGSize(width: 300, height: 620))
        case "analysis-fit-settings", "analysis-fit-diagnostics", "analysis-fit-failed":
            return (AnyView(analysisFitWorkflowSnapshot(name)), CGSize(width: DS.Size.inspector, height: DS.Size.windowMinHeight))
        case "results-fit-card": return (AnyView(resultsFitCardSnapshotView()), CGSize(width: 720, height: 220))
        default: return nil
        }
    }

    @ViewBuilder static func analysisFitWorkflowSnapshot(_ name: String) -> some View {
        let failed = name == "analysis-fit-failed"
        if let doc = try? analysisFitDocument(failed: failed), let draft = doc.workspace.analysisDraft {
            if name == "analysis-fit-diagnostics", let result = draft.lastResult, let diagnostics = result.fitDiagnostics {
                ScrollView {
                    FigureInspectorGroup(title: "Result · Live") {
                        FitResultSummary(result: result, diagnostics: diagnostics)
                    }
                    .padding(DS.Space.m)
                }
                .background(DS.windowBackground)
            } else {
                AnalysisTab(figureID: nil, project: doc.project, workspace: doc.workspace)
                    .background(DS.windowBackground)
            }
        }
    }

    private static func analysisFitDocument(failed: Bool) throws -> DavisDocument {
        var state = ProjectState()
        let tableID = try state.addTable(name: "Cooling data", rows: 6, columns: 3)
        try state.setColumnName(table: tableID, column: 0, name: "Time")
        try state.setColumnName(table: tableID, column: 1, name: "Temperature")
        try state.setColumnName(table: tableID, column: 2, name: "Temperature error")
        try state.setValues(table: tableID, column: 0, values: [1, 2, 3, 4, 5, 6])
        try state.setValues(table: tableID, column: 1, values: [12, 10, 9, 6, 3, 2])
        try state.setValues(table: tableID, column: 2, values: [0.2, 0.3, 0.3, 0.4, 0.4, 0.4])
        try state.mask(table: tableID, column: 1, rows: 5..<6)
        guard let columns = state.tables[tableID]?.columns else { throw EditError("Missing snapshot columns") }
        let fit = FitSpec(input: .init(table: tableID, x: columns[0].id, y: columns[1].id, yError: columns[2].id),
            model: .linear)
        let doc = DavisDocument(state: state, workspace: WorkspaceState())
        doc.workspace.open(.table(tableID), state: state)
        let draft = AnalysisDraft(name: "Linear fit", spec: .fit(fit))
        _ = draft.commit(into: doc.project, workspace: doc.workspace)
        doc.workspace.presentAnalysis(draft)
        if failed {
            try doc.project.perform("Mask rows") { try $0.mask(table: tableID, column: 1, rows: 2..<5) }.get()
        }
        return doc
    }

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

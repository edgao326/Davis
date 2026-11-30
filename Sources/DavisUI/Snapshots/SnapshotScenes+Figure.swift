import DavisCore
import DavisNumerics
import DavisPlot
import Foundation
import SwiftUI

extension SnapshotScenes {
    /// `figure-s03`: S03 table + scatter with error bars + quadratic fit figure,
    /// matching the right pane of `docs/mockups/01-main-window.png` (part-3 M5).
    public static func figureS03Document(includeQuadraticFit: Bool = true) -> DavisDocument {
        let s = ReferenceData.S03()
        var state = ProjectState()
        let tid = (try? state.addTable(name: "Table1", rows: s.x.count, columns: 4)) ?? UUID()
        _ = try? state.setColumnName(table: tid, column: 0, name: "x")
        _ = try? state.setColumnRole(table: tid, column: 0, role: .x)
        _ = try? state.setValues(table: tid, column: 0, values: s.x)
        _ = try? state.setColumnName(table: tid, column: 1, name: "y")
        _ = try? state.setColumnRole(table: tid, column: 1, role: .y)
        _ = try? state.setValues(table: tid, column: 1, values: s.y)
        _ = try? state.setColumnName(table: tid, column: 2, name: "dx")
        _ = try? state.setColumnRole(table: tid, column: 2, role: .xError)
        _ = try? state.setValues(table: tid, column: 2, values: s.xError ?? [])
        _ = try? state.setColumnName(table: tid, column: 3, name: "dy")
        _ = try? state.setColumnRole(table: tid, column: 3, role: .yError)
        _ = try? state.setValues(table: tid, column: 3, values: s.yError ?? [])

        let table = state.tables[tid]
        let xID = table?.columns[0].id
        let yID = table?.columns[1].id ?? UUID()
        let dxID = table?.columns[2].id
        let dyID = table?.columns[3].id

        let fit = Fitting.polynomial(x: s.x, y: s.y, sigma: nil, order: 2, errorScaling: .scaled)
        let expr = "\(fit.parameters[0]) + (\(fit.parameters[1]))*x + (\(fit.parameters[2]))*x^2"
        let theme = FigureTheme.modern

        let fid = (try? state.addFigure(name: "Graph1")) ?? UUID()
        let scatterID = UUID()
        var scatter = Series(
            id: scatterID, label: "y", kind: .scatter,
            source: .columns(table: tid, x: xID, y: yID, xError: dxID, yError: dyID, extra: []))
        scatter.style.symbol.visible = true
        scatter.style.symbol.shape = .circle
        scatter.style.symbol.size = theme.symbolSize
        scatter.style.symbol.fill = theme.seriesColors[0]
        scatter.style.errorBars.color = theme.seriesColors[0]
        scatter.style.errorBars.width = theme.errorBarWidth
        scatter.style.errorBars.cap = theme.errorBarCap

        var curve = Series(
            id: UUID(), label: "Quadratic fit", kind: .line,
            source: .function(.cartesian(expression: expr, from: s.x.min() ?? 1, to: s.x.max() ?? 11, points: 200)))
        curve.style.line.color = theme.ink
        curve.style.line.width = theme.lineWidth

        if var fig = state.figures[fid] {
            fig.layers[0].bottom.title = "x (mm)"
            fig.layers[0].left.title = "Signal (a.u.)"
            fig.layers[0].series = includeQuadraticFit ? [scatter, curve] : [scatter]
            fig.revision &+= 1
            state.figures[fid] = fig
        }

        let lid = state.figures[fid]?.layers.first?.id ?? UUID()
        var workspace = WorkspaceState()
        workspace.panes = [
            WorkspaceState.Pane(tabs: [.table(tid)], activeTab: .table(tid)),
            WorkspaceState.Pane(tabs: [.figure(fid)], activeTab: .figure(fid)),
        ]
        workspace.splitVisible = true
        workspace.focusedPane = 1
        workspace.inspectorVisible = false
        workspace.inspectorTab = "Format"
        workspace.panelVisible = false

        let doc = DavisDocument(state: state, workspace: workspace)
        doc.workspace.selection = .figure(fid)
        doc.workspace.figureSelection = .series(layer: lid, id: scatterID)
        return doc
    }

    static func figureFitScene(_ name: String) -> (AnyView, CGSize)? {
        guard name == "figure-linear-fit" || name == "figure-zoomed-linear-fit" else { return nil }
        let doc = figureS03Document(includeQuadraticFit: false)
        if case .figure(let fid) = doc.workspace.activeItem {
            doc.workspace.splitVisible = false
            doc.workspace.panes = [.init(tabs: [.figure(fid)], activeTab: .figure(fid))]
            doc.workspace.focusedPane = 0
        }
        let ctx = CommandContext(project: doc.project, workspace: doc.workspace, window: nil)
        _ = CommandRegistry.run("figure.addLinearFit", registry: .standard, context: ctx)
        doc.workspace.figureSelection = .figure
        return (AnyView(LinearFitSnapshot(document: doc, zoomed: name == "figure-zoomed-linear-fit")), minSize)
    }

    public static func figureInspectorDocument(scope: FigureInspectorScope) -> DavisDocument {
        let doc = figureS03Document()
        doc.workspace.splitVisible = false
        doc.workspace.panes = [doc.workspace.panes[1]]
        doc.workspace.focusedPane = 0
        doc.workspace.inspectorVisible = true
        doc.workspace.inspectorTab = "Format"
        if case .figure(let fid) = doc.workspace.panes[0].activeTab,
            let fig = doc.project.state.figures[fid],
            let layer = fig.layers.first
        {
            switch scope {
            case .figure: doc.workspace.figureSelection = .figure
            case .axes:
                _ = doc.project.perform("Tick settings") { state in
                    try state.updateAxis(figure: fid, layer: layer.id, edge: .bottom) {
                        $0.majorStep = 2
                        $0.minorCount = 1
                        $0.labelFormat = .decimal(2)
                        $0.labelRotation = 15
                    }
                }
                doc.workspace.figureSelection = .axis(layer: layer.id, position: .bottom)
            case .series:
                if let sid = layer.series.first?.id {
                    doc.workspace.figureSelection = .series(layer: layer.id, id: sid)
                }
            case .text: doc.workspace.figureSelection = .axisTitle(layer: layer.id, position: .bottom)
            }
        }
        return doc
    }

    public static func figureInspectorSnapshotView(scope: FigureInspectorScope) -> some View {
        let doc = figureInspectorDocument(scope: scope)
        let fid: UUID = {
            if case .figure(let id) = doc.workspace.panes[0].activeTab { return id }
            return UUID()
        }()
        return HStack(spacing: 0) {
            FigureEditorView(figureID: fid, workspace: doc.workspace, project: doc.project)
            Divider()
            InspectorHost(workspace: doc.workspace, project: doc.project)
                .frame(width: 270)
                .background(DS.windowBackground)
        }
        .frame(width: 1080, height: 720)
    }

    static func figureDetailScene(_ name: String) -> (AnyView, CGSize)? {
        if name == "figure-added-layer" {
            let doc = figureInspectorDocument(scope: .figure)
            if case .figure(let fid) = doc.workspace.activeItem,
                var series = doc.project.state.figures[fid]?.layers.first?.series.first
            {
                series.id = UUID()
                _ = doc.project.perform("Add Layer") { state in
                    let lid = try state.addLayer(figure: fid)
                    try state.addSeries(figure: fid, layer: lid, series: series)
                }
            }
            return (AnyView(ProjectWindow(document: doc)), defaultSize)
        }
        if name == "figure-axis-assignment" {
            let doc = figureTwoAxesDocument()
            if case .figure(let fid) = doc.workspace.activeItem,
                let layer = doc.project.state.figures[fid]?.layers.first, let series = layer.series.last
            {
                _ = doc.project.perform("Assign Series Axes") { state in
                    try state.assignSeriesAxes(figure: fid, layer: layer.id, series: series.id, x: .top, y: .right)
                    try state.updateAxis(figure: fid, layer: layer.id, position: .top) { $0.title = "Time (s)" }
                }
                doc.workspace.figureSelection = .series(layer: layer.id, id: series.id)
                doc.workspace.inspectorVisible = true
            }
            return (AnyView(ProjectWindow(document: doc)), defaultSize)
        }
        if name == "figure-function-sheet" {
            let series = PlotFactory.functionSeries(
                .parametric(x: "cos(t)", y: "sin(t)", from: 0, to: 2 * .pi, points: 200),
                label: "Unit circle", index: 0, theme: .modern)
            return (AnyView(FunctionCurveSheet(title: "Edit Function", action: "Save", series: series) { _, _ in true }), importSize)
        }
        if name == "figure-histogram-bins" {
            let doc = figureInspectorDocument(scope: .series)
            if case .figure(let fid) = doc.workspace.activeItem,
                let series = doc.project.state.figures[fid]?.layers.first?.series.first
            {
                _ = doc.project.perform("Histogram") { state in
                    try state.updateSeries(figure: fid, series: series.id) {
                        $0.kind = .histogram
                        $0.style.fill.visible = true
                        $0.style.histogram.automatic = false
                        $0.style.histogram.begin = 0
                        $0.style.histogram.end = 10
                        $0.style.histogram.binSize = 2
                    }
                }
            }
            return (AnyView(ProjectWindow(document: doc)), defaultSize)
        }
        guard name == "figure-series-data" else { return nil }
        let doc = figureS03Document(includeQuadraticFit: false)
        let tables = Array(doc.project.state.tables.values)
        return (AnyView(SeriesDataPicker(tables: tables, editing: nil, index: 1, theme: .plain) { _ in }), importSize)
    }

    public static func plotGallerySnapshotView() -> PlotGalleryView {
        var state = ProjectState()
        let tid = (try? state.addTable(name: "Table1", rows: 5, columns: 4)) ?? UUID()
        _ = try? state.setColumnName(table: tid, column: 0, name: "x")
        _ = try? state.setColumnRole(table: tid, column: 0, role: .x)
        _ = try? state.setColumnName(table: tid, column: 1, name: "y")
        _ = try? state.setColumnRole(table: tid, column: 1, role: .y)
        _ = try? state.setColumnName(table: tid, column: 2, name: "dx")
        _ = try? state.setColumnRole(table: tid, column: 2, role: .xError)
        _ = try? state.setColumnName(table: tid, column: 3, name: "dy")
        _ = try? state.setColumnRole(table: tid, column: 3, role: .yError)
        return PlotGalleryView(
            table: state.tables[tid], selectedColumns: [0, 1], onDecayFit: {}, onPick: { _ in })
    }

    /// `figure-two-axes`: sample 2 style figure with four axes (left + right Y scales).
    public static func figureTwoAxesDocument() -> DavisDocument {
        var state = ProjectState()
        let xs = (0..<25).map { Double($0) * 0.5 }
        let y1 = xs.map { sin($0) * 10 + 15 }
        let y2 = xs.map { cos($0 * 0.5) * 100 + 200 }
        let tid = (try? state.addTable(name: "DualAxis", rows: xs.count, columns: 3)) ?? UUID()
        _ = try? state.setColumnName(table: tid, column: 0, name: "Time")
        _ = try? state.setColumnRole(table: tid, column: 0, role: .x)
        _ = try? state.setValues(table: tid, column: 0, values: xs)
        _ = try? state.setColumnName(table: tid, column: 1, name: "Temp (C)")
        _ = try? state.setColumnRole(table: tid, column: 1, role: .y)
        _ = try? state.setValues(table: tid, column: 1, values: y1)
        _ = try? state.setColumnName(table: tid, column: 2, name: "Pressure (kPa)")
        _ = try? state.setColumnRole(table: tid, column: 2, role: .y)
        _ = try? state.setValues(table: tid, column: 2, values: y2)

        let fid = (try? state.addFigure(name: "TwoAxes")) ?? UUID()
        let theme = FigureTheme.modern
        if let t = state.tables[tid], var fig = state.figures[fid] {
            var s1 = Series(
                id: UUID(), label: "Temp", kind: .line,
                source: .columns(table: tid, x: t.columns[0].id, y: t.columns[1].id, xError: nil, yError: nil, extra: []))
            s1.style.line.color = theme.seriesColors[0]
            s1.style.line.width = theme.lineWidth
            var s2 = Series(
                id: UUID(), label: "Pressure", kind: .line,
                source: .columns(table: tid, x: t.columns[0].id, y: t.columns[2].id, xError: nil, yError: nil, extra: []))
            s2.yAxis = .right
            s2.style.line.color = theme.seriesColors[1]
            s2.style.line.width = theme.lineWidth
            fig.layers[0].bottom.title = "Time (s)"
            fig.layers[0].left.title = "Temperature (C)"
            fig.layers[0].right.visible = true
            fig.layers[0].right.title = "Pressure (kPa)"
            fig.layers[0].top.visible = true
            fig.layers[0].series = [s1, s2]
            fig.revision &+= 1
            state.figures[fid] = fig
        }
        var workspace = WorkspaceState()
        workspace.panes = [WorkspaceState.Pane(tabs: [.figure(fid)], activeTab: .figure(fid))]
        workspace.inspectorVisible = false
        let doc = DavisDocument(state: state, workspace: workspace)
        doc.workspace.selection = .figure(fid)
        return doc
    }

    /// `figure-panels`: 2 × 2 multi-layer figure.
    public static func figurePanelsDocument() -> DavisDocument {
        var state = ProjectState()
        let fid = (try? state.addFigure(name: "Panels")) ?? UUID()
        let theme = FigureTheme.modern
        let exprs = ["sin(x)", "cos(x)", "sin(2*x)*exp(-x/6)", "0.1*x^2"]
        let titles = ["(a) sin(x)", "(b) cos(x)", "(c) Damped", "(d) Quadratic"]
        if var fig = state.figures[fid] {
            LayerArrange.apply(.grid2x2, to: &fig, gap: 0.05)
            for i in 0..<4 {
                var s = Series(
                    id: UUID(), label: titles[i], kind: .line,
                    source: .function(.cartesian(expression: exprs[i], from: 0, to: 10, points: 100)))
                s.style.line.color = theme.seriesColors[i]
                s.style.line.width = theme.lineWidth
                fig.layers[i].title = titles[i]
                fig.layers[i].legend.visible = false
                fig.layers[i].series = [s]
            }
            fig.revision &+= 1
            state.figures[fid] = fig
        }
        var workspace = WorkspaceState()
        workspace.panes = [WorkspaceState.Pane(tabs: [.figure(fid)], activeTab: .figure(fid))]
        workspace.inspectorVisible = false
        let doc = DavisDocument(state: state, workspace: workspace)
        doc.workspace.selection = .figure(fid)
        return doc
    }
}

private struct LinearFitSnapshot: View {
    let document: DavisDocument
    let zoomed: Bool

    var body: some View {
        ProjectWindow(document: document)
            .onChange(of: document.workspace.figureActions != nil, initial: true) { _, ready in
                guard zoomed, ready else { return }
                for _ in 0..<4 { document.workspace.figureActions?.zoomIn() }
            }
    }
}

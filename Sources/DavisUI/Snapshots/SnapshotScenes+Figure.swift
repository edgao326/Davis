import DavisCore
import DavisNumerics
import DavisPlot
import Foundation

extension SnapshotScenes {
    /// `figure-s03`: S03 table + scatter with error bars + quadratic fit figure,
    /// matching the right pane of `docs/mockups/01-main-window.png` (part-3 M5).
    public static func figureS03Document() -> DavisDocument {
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
        let theme = FigureTheme.plain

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
            fig.layers[0].series = [scatter, curve]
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
}

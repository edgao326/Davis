import DavisCore
import SwiftUI

extension SnapshotScenes {
    static let diagnosticSceneNames = [
        "diagnostic-grouped-box", "diagnostic-normal-qq", "diagnostic-residuals", "diagnostic-plot-mapping",
    ]

    static func diagnosticScene(_ name: String) -> (AnyView, CGSize)? {
        guard diagnosticSceneNames.contains(name) else { return nil }
        var state = ProjectState()
        let n = 20
        guard let tid = try? state.addTable(name: "Plant growth", rows: n, columns: 3),
            var table = state.tables[tid] else { return nil }
        let x = (1...n).map(Double.init)
        let y = x.map { 2 + $0 * 0.24 + sin($0 * 1.6) * 0.5 }
        table.columns[0].name = "Day"
        table.columns[0].values = .number(x)
        table.columns[1].name = "Growth"
        table.columns[1].unit = "cm"
        table.columns[1].values = .number(y)
        table.columns[2].name = "Treatment"
        table.columns[2].values = .text(x.map { $0 <= 10 ? "Control" : "Fertilizer" })
        state.tables[tid] = table
        let response = table.columns[1].id
        let groups = table.columns[2].id
        let request: DiagnosticFigureRequest
        switch name {
        case "diagnostic-plot-mapping":
            let draft = DiagnosticPlotDraft(table: table, selection: .columns([1, 2], active: 1), fitIDs: [])
            let mapping = DiagnosticPlotMapping(draft: .constant(draft), state: state, onCreate: { _ in })
                .padding(DS.Space.xl)
                .frame(width: DS.Size.inspectorMax)
            return (
                AnyView(mapping.frame(maxWidth: .infinity, maxHeight: .infinity).background(DS.windowBackground)),
                minSize
            )
        case "diagnostic-normal-qq":
            request = .normalQQ(table: tid, response: response, scope: .all)
        case "diagnostic-residuals":
            let input = DataRange(table: tid, x: table.columns[0].id, y: response)
            guard let fit = try? state.addDerivation(
                name: "Growth trend", spec: .fit(FitSpec(input: input, model: .linear))
            ) else { return nil }
            DerivationEngine.update(&state)
            request = .residuals(fit: fit)
        default:
            table.columns[1].values = .number(Array(y.dropLast()) + [20])
            state.tables[tid] = table
            request = .groupedBox(table: tid, response: response, group: groups, scope: .all)
        }
        guard let figure = try? state.addDiagnosticFigure(request) else { return nil }
        var workspace = WorkspaceState()
        workspace.panes = [.init(tabs: [.figure(figure)], activeTab: .figure(figure))]
        let document = DavisDocument(state: state, workspace: workspace)
        document.workspace.selection = .figure(figure)
        return (AnyView(ProjectWindow(document: document)), minSize)
    }
}

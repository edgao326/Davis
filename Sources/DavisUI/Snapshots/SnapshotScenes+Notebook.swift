import DavisCore
import SwiftUI

extension SnapshotScenes {
    static let notebookSceneNames = ["notebook-linked", "notebook-frozen-narrow"]

    static func notebookScene(_ name: String) -> (AnyView, CGSize)? {
        guard notebookSceneNames.contains(name) else { return nil }
        let frozen = name == "notebook-frozen-narrow"
        var state = ProjectState()
        if let table = try? state.addTable(name: "Cooling data", rows: 5, columns: 2),
            let columns = state.tables[table]?.columns.map(\.id)
        {
            try? state.setColumnName(table: table, column: 0, name: "Time")
            try? state.setColumnName(table: table, column: 1, name: "Temperature")
            state.tables[table]?.columns[0].unit = "s"
            state.tables[table]?.columns[1].unit = "°C"
            try? state.setValues(table: table, column: 0, values: [0, 1, 2, 3, 4])
            try? state.setValues(table: table, column: 1, values: [30, 27, 24, 22, 20])
            let input = DataRange(table: table, x: columns[0], y: columns[1])
            _ = try? state.addDerivation(name: "Cooling trend", spec: .fit(FitSpec(input: input, model: .linear)))
            DerivationEngine.update(&state)
            state.setNotebookTitle("Cooling experiment")
            state.addNotebookProse(title: "Method Notes", text: "We recorded temperature once a second and fitted a linear trend over the measured interval.")
            if let figure = try? state.addFigure(name: "Temperature over time"),
                let layer = state.figures[figure]?.layers.first?.id
            {
                let series = Series(id: UUID(), label: "Temperature", kind: .line,
                                    source: .columns(table: table, x: columns[0], y: columns[1],
                                                     xError: nil, yError: nil, extra: []))
                _ = try? state.addSeries(figure: figure, layer: layer, series: series)
                let source = NotebookBlock.Source.figure(figure)
                try? state.addNotebookSource(source)
                if frozen, let id = state.notebook?.blocks.last?.id,
                    let snapshot = try? NotebookReport.capture(source, in: state)
                {
                    try? state.freezeNotebookBlock(id, snapshot: snapshot)
                }
            }
            if let card = state.results.first {
                state.results[0].result.lastComputedAt = SampleBuilder.fixedDate
                let source = NotebookBlock.Source.result(card.id)
                try? state.addNotebookSource(source)
            }
        }
        var workspace = WorkspaceState()
        workspace.inspectorVisible = false
        workspace.panes = [.init(tabs: [state.notebookNode], activeTab: state.notebookNode)]
        return (AnyView(ProjectWindow(document: DavisDocument(state: state, workspace: workspace))),
                frozen ? minSize : defaultSize)
    }
}

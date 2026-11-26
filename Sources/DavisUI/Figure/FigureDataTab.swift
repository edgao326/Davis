import DavisCore
import SwiftUI

/// Figure inspector **Data** tab: series column bindings, Show in Table, Add Series (UI §8.4, part-3 M6).
public struct FigureDataTab: View {
    let figureID: UUID
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

    public init(figureID: UUID, workspace: WorkspaceModel, project: ProjectModel) {
        self.figureID = figureID
        self.workspace = workspace
        self.project = project
    }

    public var body: some View {
        let _ = project.revision
        if let figure = project.state.figures[figureID], let layer = figure.layers.first {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.l) {
                    FigureInspectorGroup(title: String(localized: "Series in Layer 1")) {
                        ForEach(layer.series, id: \.id) { series in
                            VStack(alignment: .leading, spacing: DS.Space.xs) {
                                HStack {
                                    Text(series.label)
                                        .font(DS.Fonts.body)
                                    Spacer()
                                    if case .columns(let tid, _, _, _, _, _) = series.source {
                                        Button(String(localized: "Show in Table")) {
                                            workspace.openInSplit(.table(tid), state: project.state)
                                        }
                                        .controlSize(.small)
                                    }
                                }
                                Text(sourceSummary(series.source))
                                    .font(DS.Fonts.status)
                                    .foregroundStyle(DS.secondaryLabel)
                            }
                            .padding(.vertical, DS.Space.xs)
                            Divider()
                        }

                        Button(String(localized: "Add Series")) {
                            addFirstAvailableSeries(to: layer.id)
                        }
                        .controlSize(.small)
                    }
                }
                .padding(DS.Space.m)
            }
        }
    }

    private func sourceSummary(_ source: SeriesSource) -> String {
        switch source {
        case .columns(let tid, let xid, let yid, _, _, _):
            let tName = project.state.tables[tid]?.name ?? "Table"
            let xName = project.state.tables[tid]?.columns.first(where: { $0.id == xid })?.name ?? "row"
            let yName = project.state.tables[tid]?.columns.first(where: { $0.id == yid })?.name ?? "y"
            return "\(tName): \(xName) → \(yName)"
        case .function(let fn):
            switch fn {
            case .cartesian(let expr, _, _, _): return "f(x) = \(expr)"
            case .parametric(let x, let y, _, _, _): return "x=\(x), y=\(y)"
            case .polar(let r, _, _, _, _): return "r(t) = \(r)"
            }
        case .matrix(let mid):
            return project.state.matrices[mid]?.name ?? "Matrix"
        }
    }

    private func addFirstAvailableSeries(to layerID: UUID) {
        guard let table = project.state.tables.values.first,
            let yCol = table.columns.first(where: { $0.role == .y }) ?? table.columns.first
        else { return }
        let xCol = table.columns.first(where: { $0.role == .x })
        _ = project.perform(String(localized: "Add Series")) { state in
            let s = Series(
                id: UUID(), label: yCol.name, kind: .line,
                source: .columns(table: table.id, x: xCol?.id, y: yCol.id, xError: nil, yError: nil, extra: []))
            try state.addSeries(figure: figureID, layer: layerID, series: s)
        }
    }
}

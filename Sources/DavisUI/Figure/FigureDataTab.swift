import DavisCore
import SwiftUI

enum FigureSeriesDataRequest: Equatable {
    case add(UUID)
    case edit(UUID, UUID, UUID)
}

/// Figure inspector **Data** tab: series column bindings, Show in Table, Add Series (UI §8.4, part-3 M6).
public struct FigureDataTab: View {
    private struct DataRequest: Identifiable {
        let id = UUID()
        let layerID: UUID
        let series: Series?
        var function = false
    }

    let figureID: UUID
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel
    @State private var selectedLayerID: UUID?
    @State private var request: DataRequest?

    public init(figureID: UUID, workspace: WorkspaceModel, project: ProjectModel) {
        self.figureID = figureID
        self.workspace = workspace
        self.project = project
    }

    public var body: some View {
        let _ = project.revision
        if let figure = project.state.figures[figureID], let fallback = figure.layers.first {
            let canvasLayer = CanvasSelection(element: workspace.figureSelection).layerID
            let layer = figure.layers.first { $0.id == (selectedLayerID ?? canvasLayer) } ?? fallback
            let tables = project.state.tables.values
                .filter { !SeriesDataDraft.valueColumns($0).isEmpty }
                .sorted { ($0.name, $0.id.uuidString) < ($1.name, $1.id.uuidString) }
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.l) {
                    FigureInspectorGroup(title: String(localized: "Data Series")) {
                        if figure.layers.count > 1 {
                            Picker(String(localized: "Layer"), selection: Binding(
                                get: { layer.id }, set: { selectedLayerID = $0 }
                            )) {
                                ForEach(Array(figure.layers.enumerated()), id: \.element.id) { offset, target in
                                    Text(String(localized: "Layer \(offset + 1)")).tag(target.id)
                                }
                            }
                            .controlSize(.small)
                        }
                        ForEach(layer.series, id: \.id) { series in
                            let diagnostic = diagnosticSource(for: series, figure: figure)
                            VStack(alignment: .leading, spacing: DS.Space.xs) {
                                HStack {
                                    Text(series.label)
                                        .font(DS.Fonts.body)
                                    Spacer()
                                    if let tid = diagnostic?.request.sourceTable(in: project.state)
                                        ?? regularSourceTable(for: series, diagnostic: diagnostic),
                                        project.state.tables[tid] != nil
                                    {
                                        Button(String(localized: "Show in Table")) {
                                            workspace.openInSplit(.table(tid), state: project.state)
                                        }
                                        .controlSize(.small)
                                    }
                                }
                                Text(diagnostic.map(diagnosticSummary) ?? sourceSummary(series.source))
                                    .font(DS.Fonts.status)
                                    .foregroundStyle(DS.secondaryLabel)
                                if case .columns = series.source, diagnostic == nil {
                                    Button(String(localized: "Edit Data…")) {
                                        request = DataRequest(layerID: layer.id, series: series)
                                    }
                                    .controlSize(.small)
                                } else if case .function = series.source {
                                    Button(String(localized: "Edit Function…")) {
                                        request = DataRequest(layerID: layer.id, series: series, function: true)
                                    }
                                    .controlSize(.small)
                                }
                            }
                            .padding(.vertical, DS.Space.xs)
                            Divider()
                        }

                        Button(String(localized: "Add Series…")) {
                            request = DataRequest(layerID: layer.id, series: nil)
                        }
                        .controlSize(.small)
                        .disabled(tables.isEmpty)
                        Button(String(localized: "Add Function…")) {
                            request = DataRequest(layerID: layer.id, series: nil, function: true)
                        }
                        .controlSize(.small)
                    }
                }
                .padding(DS.Space.m)
            }
            .onChange(of: workspace.figureSeriesDataRequest, initial: true) { _, command in
                switch command {
                case .add(let id) where id == figureID:
                    request = DataRequest(layerID: layer.id, series: nil)
                case .edit(let id, let layerID, let seriesID) where id == figureID:
                    if let series = figure.layers.first(where: { $0.id == layerID })?
                        .series.first(where: { $0.id == seriesID }),
                        diagnosticSource(for: series, figure: figure) == nil
                    {
                        request = DataRequest(layerID: layerID, series: series)
                    }
                default: return
                }
                workspace.figureSeriesDataRequest = nil
            }
            .sheet(item: $request) { request in
                let requestLayer = figure.layers.first(where: { $0.id == request.layerID }) ?? layer
                let theme = figure.themeName.map { FigureTheme.named($0) } ?? .plain
                if request.function {
                    let editing = request.series != nil
                    FunctionCurveSheet(
                        title: editing ? String(localized: "Edit Function") : String(localized: "Add Function"),
                        action: editing ? String(localized: "Save") : String(localized: "Add"),
                        series: request.series
                    ) { label, source in
                        var series = request.series ?? PlotFactory.functionSeries(
                            source, label: label, index: requestLayer.series.count, theme: theme)
                        series.label = label
                        series.source = .function(source)
                        return save(series, request: request)
                    }
                } else {
                    SeriesDataPicker(tables: tables, editing: request.series, index: requestLayer.series.count, theme: theme) {
                        _ = save($0, request: request)
                    }
                }
            }
        }
    }

    private func diagnosticSource(for series: Series, figure: Figure) -> DiagnosticFigureSource? {
        guard let source = figure.diagnosticSource,
            case .columns(let tid, _, _, _, _, _) = series.source, tid == source.tableID
        else { return nil }
        return source
    }

    private func regularSourceTable(for series: Series, diagnostic: DiagnosticFigureSource?) -> UUID? {
        guard diagnostic == nil, case .columns(let tid, _, _, _, _, _) = series.source else { return nil }
        return tid
    }

    private func diagnosticSummary(_ source: DiagnosticFigureSource) -> String {
        do {
            let data = try source.request.resolve(in: project.state)
            let table = source.request.sourceTable(in: project.state).flatMap { project.state.tables[$0]?.name }
            return [table, "\(data.xTitle) → \(data.yTitle)"].compactMap { $0 }.joined(separator: ": ")
        } catch {
            return (error as? EditError)?.message ?? error.localizedDescription
        }
    }

    private func sourceSummary(_ source: SeriesSource) -> String {
        switch source {
        case .columns(let tid, let xid, let yid, let xe, let ye, _):
            let tName = project.state.tables[tid]?.name ?? "Table"
            let xName = project.state.tables[tid]?.columns.first(where: { $0.id == xid })?.name ?? "row"
            let yName = project.state.tables[tid]?.columns.first(where: { $0.id == yid })?.name ?? "y"
            let errors = [xe, ye].compactMap { id in
                project.state.tables[tid]?.columns.first(where: { $0.id == id })?.name
            }
            let mapping = "\(tName): \(xName) → \(yName)"
            return errors.isEmpty ? mapping : "\(mapping) · \(String(localized: "Errors")): \(errors.joined(separator: ", "))"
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

    private func save(_ series: Series, request: DataRequest) -> Bool {
        let action = request.function
            ? (request.series == nil ? String(localized: "Add Function") : String(localized: "Edit Function"))
            : (request.series == nil ? String(localized: "Add Series") : String(localized: "Edit Series Data"))
        if case .success = project.perform(
            action, {
            state in
            if request.series == nil {
                try state.addSeries(figure: figureID, layer: request.layerID, series: series)
            } else {
                try state.updateSeries(figure: figureID, series: series.id) { $0 = series }
            }
        }) {
            workspace.figureSelection = .series(layer: request.layerID, id: series.id)
            return true
        }
        return false
    }
}

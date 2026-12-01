import DavisCore
import SwiftUI

struct DiagnosticPlotDraft {
    enum Kind: String, CaseIterable {
        case groupedBox = "Grouped Box Plot"
        case normalQQ = "Normal Q–Q Plot"
        case residuals = "Residual Plot"
    }

    let tableID: UUID?
    let scope: RowScope
    let fitIDs: [UUID]
    var kind: Kind
    var response: UUID?
    var group: UUID?
    var fit: UUID?

    init(table: DavisCore.Table?, selection: GridSelection?, fitIDs: [UUID]) {
        tableID = table?.id
        self.fitIDs = fitIDs
        fit = fitIDs.count == 1 ? fitIDs.first : nil
        kind = table == nil ? .residuals : .groupedBox
        let selected = selection?.selectedColumnIndices.compactMap { index in
            table?.columns.indices.contains(index) == true ? table?.columns[index] : nil
        } ?? []
        let numeric = selected.filter(Self.isNumeric)
        response = numeric.count == 1 ? numeric.first?.id : nil
        let groups = selected.filter {
            if case .text = $0.values { return true }
            return false
        }
        group = groups.count == 1 ? groups.first?.id : nil
        switch selection {
        case .rows, .cells:
            if case .cells(let anchor, let active) = selection, anchor.row == active.row {
                scope = .all
            } else if let table, let selection {
                let rows = selection.rowSet(limit: table.rowCount)
                scope = rows.count == table.rowCount ? .all : .rows(RowSet(ranges: Array(rows.rangeView)))
            } else {
                scope = .all
            }
        default:
            scope = .all
        }
    }

    static func isNumeric(_ column: Column) -> Bool {
        if case .number = column.values { return true }
        return false
    }

    var request: DiagnosticFigureRequest? {
        switch kind {
        case .groupedBox:
            guard let tableID, let response, let group else { return nil }
            return .groupedBox(table: tableID, response: response, group: group, scope: scope)
        case .normalQQ:
            guard let tableID, let response else { return nil }
            return .normalQQ(table: tableID, response: response, scope: scope)
        case .residuals:
            return fit.map { .residuals(fit: $0) }
        }
    }

    static func availableFits(in state: ProjectState, for item: NodeRef?) -> [UUID] {
        let fits = state.derivations.values.filter { derivation in
            guard derivation.result != nil, case .fit(let fit) = derivation.spec else { return false }
            switch item {
            case .table(let id):
                return fit.input.table == id || derivation.output.tableID == id
            case .figure(let id):
                guard let figure = state.figures[id] else { return false }
                if case .residuals(let fitID) = figure.diagnosticSource?.request {
                    return fitID == derivation.id
                }
                return figure.layers.flatMap(\.series).contains { series in
                    guard case .columns(let table, _, let y, _, _, _) = series.source else { return false }
                    return derivation.output.tableID == table && derivation.output.columns.contains(y)
                }
            default:
                return false
            }
        }
        return fits.sorted { ($0.name, $0.id.uuidString) < ($1.name, $1.id.uuidString) }.map(\.id)
    }

    @discardableResult
    static func create(_ request: DiagnosticFigureRequest, context: CommandContext) -> Bool {
        var id: UUID?
        let result = context.project.perform(String(localized: "New Diagnostic Plot")) {
            id = try $0.addDiagnosticFigure(request)
        }
        guard case .success = result, let id else { return false }
        context.workspace.openInSplit(.figure(id), state: context.project.state)
        return true
    }
}

struct DiagnosticPlotMapping: View {
    @Binding var draft: DiagnosticPlotDraft
    let state: ProjectState
    let onCreate: (DiagnosticFigureRequest) -> Void

    private var table: DavisCore.Table? { draft.tableID.flatMap { state.tables[$0] } }

    var body: some View {
        let request = draft.request
        let preview = request.map { request in Result { try request.resolve(in: state) } }
        VStack(alignment: .leading, spacing: DS.Space.m) {
            Text("Plot Mapping")
                .font(DS.Fonts.bodySemibold)
                .accessibilityAddTraits(.isHeader)
            Picker("Plot", selection: $draft.kind) {
                ForEach(DiagnosticPlotDraft.Kind.allCases, id: \.self) { kind in
                    if draft.tableID != nil || kind == .residuals {
                        Text(kind.rawValue).tag(kind)
                    }
                }
            }
            if draft.kind == .residuals {
                Picker("Fit result", selection: $draft.fit) {
                    Text("Choose a fit").tag(nil as UUID?)
                    ForEach(draft.fitIDs, id: \.self) { id in
                        if let fit = state.derivations[id] {
                            Text(fit.result?.title ?? fit.name).tag(Optional(id))
                        }
                    }
                }
                if let tableID = request?.sourceTable(in: state), let source = state.tables[tableID] {
                    Text("Source: \(source.name)")
                        .font(DS.Fonts.status)
                }
            } else if let table {
                Text("Source: \(table.name)")
                    .font(DS.Fonts.status)
                picker("Values (Y)", selection: $draft.response,
                    columns: table.columns.filter(DiagnosticPlotDraft.isNumeric))
                if draft.kind == .groupedBox {
                    picker("Groups (X)", selection: $draft.group, columns: table.columns)
                }
                Text(draft.scope.selection == nil ? "All rows" : "Selected rows")
                    .font(DS.Fonts.status)
            }

            switch preview {
            case .success(let data):
                Text("X: \(data.xTitle)\nY: \(data.yTitle)")
                if let counts = data.counts {
                    Text("\(counts.used) used · \(counts.total - counts.used) excluded")
                    Text("Masked and missing values are excluded.")
                }
                if !data.groupLabels.isEmpty {
                    Text("Group order: \(data.groupLabels.joined(separator: ", "))")
                        .lineLimit(3)
                } else if draft.kind == .normalQQ {
                    Text("Compare sorted values against the expected quantiles of a normal distribution.")
                } else {
                    Text("Points show observed minus fitted values. The dashed line marks zero.")
                }
                createButton(request, enabled: true)
            case .failure(let error):
                Text((error as? EditError)?.message ?? error.localizedDescription)
                createButton(request, enabled: false)
            case nil:
                Text(incompleteReason)
                createButton(request, enabled: false)
            }
        }
        .font(DS.Fonts.body)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func createButton(_ request: DiagnosticFigureRequest?, enabled: Bool) -> some View {
        HStack {
            Spacer()
            Button("Create Plot") {
                if let request { onCreate(request) }
            }
            .buttonStyle(.borderedProminent)
            .disabled(!enabled)
        }
    }

    private var incompleteReason: String {
        if draft.kind == .residuals {
            return draft.fitIDs.isEmpty ? "Run a fit on this data first." : "Choose the fit to diagnose."
        }
        if table == nil { return "The source table no longer exists." }
        return draft.kind == .groupedBox
            ? "Choose a numeric values column and a different groups column."
            : "Choose a numeric column to compare with a normal distribution."
    }

    private func picker(_ title: String, selection: Binding<UUID?>, columns: [Column]) -> some View {
        Picker(title, selection: selection) {
            Text("Choose a column").tag(nil as UUID?)
            ForEach(columns, id: \.id) { column in
                Text(column.name).tag(Optional(column.id))
            }
        }
    }
}

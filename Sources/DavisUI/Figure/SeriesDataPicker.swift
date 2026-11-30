import DavisCore
import SwiftUI

struct SeriesDataDraft {
    var tableID: UUID?
    var x: UUID?
    var y: UUID?
    var xError: UUID?
    var yError: UUID?
    var kind = SeriesKind.line

    init(table: DavisCore.Table?, editing series: Series? = nil) {
        if let series, case .columns(let tid, let x, let y, let xe, let ye, _) = series.source {
            tableID = tid
            self.x = x
            self.y = y
            xError = xe
            yError = ye
            kind = series.kind
        } else {
            selectTable(table)
        }
    }

    static func valueColumns(_ table: DavisCore.Table) -> [Column] {
        table.columns.filter {
            switch $0.values {
            case .number, .date: return true
            default: return false
            }
        }
    }

    static func errorColumns(_ table: DavisCore.Table) -> [Column] {
        table.columns.filter { if case .number = $0.values { return true }; return false }
    }

    mutating func selectTable(_ table: DavisCore.Table?) {
        tableID = table?.id
        let columns = table.map(Self.valueColumns) ?? []
        y = (columns.first { $0.role == .y } ?? columns.first { $0.role != .x } ?? columns.first)?.id
        x = columns.first { $0.role == .x && $0.id != y }?.id
        xError = nil
        yError = nil
        if let table, let index = table.columns.firstIndex(where: { $0.id == y }) {
            let errors = PlotFactory.errorColumns(for: index, in: table)
            xError = errors.x?.id
            yError = errors.y?.id
        }
    }

    func makeSeries(
        table: DavisCore.Table, editing existing: Series?, index: Int, theme: FigureTheme
    ) -> Series? {
        let values = Set(Self.valueColumns(table).map(\.id))
        let errors = Set(Self.errorColumns(table).map(\.id))
        guard table.id == tableID, let y, values.contains(y),
            let column = table.columns.first(where: { $0.id == y }),
            x.map(values.contains) ?? true,
            xError.map(errors.contains) ?? true,
            yError.map(errors.contains) ?? true else { return nil }
        let fresh = PlotFactory.boundSeries(
            kind: kind, table: table, x: x, y: column, xError: xError, yError: yError,
            index: index, theme: theme)
        guard var existing,
            case .columns(let priorTable, let priorX, let priorY, let priorXE, let priorYE, let extra) = existing.source
        else { return fresh }
        existing.explicitColumnBindings = true
        existing.source = .columns(table: table.id, x: x, y: y, xError: xError, yError: yError, extra: extra)
        if priorTable != table.id || priorX != x || priorY != y {
            existing.rows = nil
        }
        if priorXE == nil && priorYE == nil && (xError != nil || yError != nil) {
            existing.style.errorBars.plus = true
            existing.style.errorBars.minus = true
        }
        return existing
    }
}

struct SeriesDataPicker: View {
    let tables: [DavisCore.Table]
    let editing: Series?
    let index: Int
    let theme: FigureTheme
    let onSave: (Series) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var draft: SeriesDataDraft

    init(tables: [DavisCore.Table], editing: Series?, index: Int, theme: FigureTheme, onSave: @escaping (Series) -> Void) {
        self.tables = tables
        self.editing = editing
        self.index = index
        self.theme = theme
        self.onSave = onSave
        _draft = State(initialValue: SeriesDataDraft(table: tables.first, editing: editing))
    }

    private var table: DavisCore.Table? { tables.first { $0.id == draft.tableID } }

    var body: some View {
        let series = table.flatMap { draft.makeSeries(table: $0, editing: editing, index: index, theme: theme) }
        VStack(alignment: .leading, spacing: DS.Space.l) {
            Text(editing == nil ? String(localized: "Add Data Series") : String(localized: "Edit Series Data"))
                .font(DS.Fonts.bodySemibold)
            Form {
                if canChangeTable {
                    Picker(String(localized: "Table"), selection: Binding(
                        get: { draft.tableID },
                        set: { id in draft.selectTable(tables.first { $0.id == id }) }
                    )) {
                        ForEach(tables, id: \.id) { Text($0.name).tag(Optional($0.id)) }
                    }
                } else if let table {
                    LabeledContent(String(localized: "Table"), value: table.name)
                }
                if let table {
                    let values = SeriesDataDraft.valueColumns(table)
                    let errors = SeriesDataDraft.errorColumns(table)
                    columns(String(localized: "X"), $draft.x, values, empty: String(localized: "Row number"))
                    columns(String(localized: "Y"), $draft.y, values, empty: String(localized: "Choose a column"))
                    columns(String(localized: "X error"), $draft.xError, errors, empty: String(localized: "None"))
                    columns(String(localized: "Y error"), $draft.yError, errors, empty: String(localized: "None"))
                }
                if editing == nil {
                    Picker(String(localized: "Plot type"), selection: $draft.kind) {
                        Text(String(localized: "Line")).tag(SeriesKind.line)
                        Text(String(localized: "Scatter")).tag(SeriesKind.scatter)
                        Text(String(localized: "Line + Symbol")).tag(SeriesKind.lineSymbol)
                    }
                }
            }
            HStack {
                Spacer()
                Button(String(localized: "Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(editing == nil ? String(localized: "Add") : String(localized: "Save")) {
                    guard let series else { return }
                    onSave(series)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(series == nil)
            }
        }
        .padding(DS.Space.xl)
        .frame(width: DS.Size.paletteWidth)
    }

    private var canChangeTable: Bool {
        if let editing, case .columns(_, _, _, _, _, let extra) = editing.source { return extra.isEmpty }
        return true
    }

    private func columns(_ label: String, _ selection: Binding<UUID?>, _ columns: [Column], empty: String) -> some View {
        Picker(label, selection: selection) {
            Text(empty).tag(UUID?.none)
            ForEach(columns, id: \.id) { Text($0.name).tag(Optional($0.id)) }
        }
    }
}

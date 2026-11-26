import DavisCore
import SwiftUI

/// The table editor's Format tab (UI §7): Column (multi-edit with "—" on
/// mixed values), Formula, and Table sections.
public struct TableInspector: View {
    let tableID: UUID
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

    public init(tableID: UUID, workspace: WorkspaceModel, project: ProjectModel) {
        self.tableID = tableID
        self.workspace = workspace
        self.project = project
    }

    private var table: DavisCore.Table? { project.state.tables[tableID] }

    /// The columns the Column section edits: the grid selection's columns, or
    /// the active cell's column.
    var selectedColumns: [Int] {
        guard let table else { return [] }
        if let selection = workspace.tableSelection {
            let set = selection.columnSet(limit: table.columns.count)
            if !set.isEmpty { return set.sorted() }
        }
        return []
    }

    public var body: some View {
        let _ = project.revision
        if let table {
            InspectorSection(title: String(localized: "Column")) {
                ColumnSection(
                    tableID: tableID, columns: selectedColumns,
                    project: project)
            }
            InspectorSection(title: String(localized: "Formula")) {
                FormulaSection(
                    tableID: tableID, columns: selectedColumns,
                    workspace: workspace, project: project)
            }
            InspectorSection(title: String(localized: "Table")) {
                TableSection(table: table, project: project)
            }
        }
    }
}

/// Column: Name · Role · Type · Format · Digits · Comment (UI §7).
struct ColumnSection: View {
    let tableID: UUID
    let columns: [Int]
    let project: ProjectModel

    private var table: DavisCore.Table? { project.state.tables[tableID] }
    private var first: Column? {
        guard let index = columns.first else { return nil }
        return table?.columns[safe: index]
    }

    private func mixed<T: Equatable>(_ keyPath: KeyPath<Column, T>) -> T? {
        guard let table, let first = columns.first,
            let initial = table.columns[safe: first]?[keyPath: keyPath]
        else { return nil }
        for index in columns.dropFirst() {
            if table.columns[safe: index]?[keyPath: keyPath] != initial {
                return nil
            }
        }
        return initial
    }

    var body: some View {
        InspectorRow(label: String(localized: "Name")) {
            let value = mixed(\.name)
            TextField(
                String(localized: "Column name"),
                text: Binding(
                    get: { value ?? "" },
                    set: { rename($0) })
            )
            .textFieldStyle(.roundedBorder)
            .overlay(alignment: .leading) {
                if value == nil {
                    Text("—").font(DS.Fonts.control)
                        .foregroundStyle(DS.tertiaryLabel)
                        .padding(.leading, DS.Space.s)
                }
            }
        }
        InspectorRow(label: String(localized: "Role")) {
            Picker(
                String(localized: "Role"),
                selection: Binding(
                    get: { mixed(\.role) },
                    set: { setRole($0) })
            ) {
                ForEach(
                    [ColumnRole.x, .y, .z, .xError, .yError, .label, .none],
                    id: \.self
                ) { role in
                    Text(roleTitle(role)).tag(Optional(role))
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .overlay(alignment: .leading) {
                if mixed(\.role) == nil {
                    Text("—").font(DS.Fonts.control)
                        .foregroundStyle(DS.tertiaryLabel)
                }
            }
        }
        InspectorRow(label: String(localized: "Type")) {
            Picker(
                String(localized: "Type"),
                selection: Binding(
                    get: { columnType() },
                    set: { setType($0) })
            ) {
                Text(String(localized: "Numeric")).tag("number")
                Text(String(localized: "Text")).tag("text")
                Text(String(localized: "Date & Time")).tag("date")
                Text(String(localized: "Month")).tag("month")
                Text(String(localized: "Day of Week")).tag("weekday")
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
        if columnType() == "number" {
            InspectorRow(label: String(localized: "Format")) {
                Picker(
                    String(localized: "Format"),
                    selection: Binding(
                        get: { formatKind() },
                        set: { setFormatKind($0) })
                ) {
                    Text(String(localized: "Automatic")).tag("automatic")
                    Text(String(localized: "Decimal")).tag("decimal")
                    Text(String(localized: "Scientific")).tag("scientific")
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }
            InspectorRow(label: String(localized: "Digits")) {
                Stepper(
                    value: Binding(
                        get: { digits() },
                        set: { setDigits($0) }), in: 1...15
                ) {
                    Text("\(digits())")
                        .font(DS.Fonts.control)
                }
            }
        }
        InspectorRow(label: String(localized: "Comment")) {
            TextField(
                String(localized: "Comment"),
                text: Binding(
                    get: { mixed(\.comment) ?? "" },
                    set: { setComment($0) })
            )
            .textFieldStyle(.roundedBorder)
        }
    }

    private func roleTitle(_ role: ColumnRole) -> String {
        switch role {
        case .x: return "X"
        case .y: return "Y"
        case .z: return "Z"
        case .xError: return "xErr"
        case .yError: return "yErr"
        case .label: return "Lbl"
        case .none: return "–"
        }
    }

    private func columnType() -> String {
        guard let column = first else { return "number" }
        switch column.values {
        case .text: return "text"
        case .number: return "number"
        case .date:
            switch column.format {
            case .month: return "month"
            case .weekday: return "weekday"
            default: return "date"
            }
        }
    }

    private func formatKind() -> String {
        guard let column = first else { return "automatic" }
        switch column.format {
        case .decimal: return "decimal"
        case .scientific: return "scientific"
        default: return "automatic"
        }
    }

    private func digits() -> Int {
        guard let column = first else { return 6 }
        switch column.format {
        case .automatic(let n): return n
        case .decimal(let n), .scientific(let n): return n
        default: return 6
        }
    }

    private func each(_ action: String, _ edit: @escaping (inout ProjectState, Int) throws -> Void) {
        _ = project.perform(action) { state in
            for index in columns { try edit(&state, index) }
        }
    }

    private func rename(_ name: String) {
        guard columns.count == 1, let index = columns.first else { return }
        _ = project.perform(String(localized: "Rename Column")) { state in
            try state.setColumnName(table: tableID, column: index, name: name)
        }
    }

    private func setRole(_ role: ColumnRole?) {
        guard let role else { return }
        each(String(localized: "Set Role")) {
            try $0.setColumnRole(table: tableID, column: $1, role: role)
        }
    }

    private func setType(_ type: String) {
        each(String(localized: "Set Type")) { state, index in
            switch type {
            case "month":
                try state.setColumnType(table: tableID, column: index, type: "date")
                try state.setColumnFormat(
                    table: tableID, column: index,
                    format: .month(short: true))
            case "weekday":
                try state.setColumnType(table: tableID, column: index, type: "date")
                try state.setColumnFormat(
                    table: tableID, column: index,
                    format: .weekday(short: true))
            case "date":
                try state.setColumnType(table: tableID, column: index, type: "date")
                try state.setColumnFormat(
                    table: tableID, column: index,
                    format: .date(pattern: "yyyy-MM-dd"))
            default:
                try state.setColumnType(table: tableID, column: index, type: type)
            }
        }
    }

    private func setFormatKind(_ kind: String) {
        each(String(localized: "Set Format")) { state, index in
            let current =
                state.tables[tableID]?.columns[safe: index]?.format
                ?? .automatic(significant: 6)
            let n: Int
            switch current {
            case .automatic(let s): n = s
            case .decimal(let p), .scientific(let p): n = p
            default: n = 6
            }
            let format: ColumnFormat =
                kind == "decimal"
                ? .decimal(places: n)
                : kind == "scientific" ? .scientific(places: n) : .automatic(significant: n)
            try state.setColumnFormat(table: tableID, column: index, format: format)
        }
    }

    private func setDigits(_ n: Int) {
        each(String(localized: "Set Digits")) { state, index in
            let current =
                state.tables[tableID]?.columns[safe: index]?.format
                ?? .automatic(significant: 6)
            let format: ColumnFormat
            switch current {
            case .decimal: format = .decimal(places: n)
            case .scientific: format = .scientific(places: n)
            default: format = .automatic(significant: n)
            }
            try state.setColumnFormat(table: tableID, column: index, format: format)
        }
    }

    private func setComment(_ text: String) {
        each(String(localized: "Set Comment")) { state, index in
            try state.setColumnComment(table: tableID, column: index, comment: text)
        }
    }
}

/// Table: Name · Label · Rows · Columns · Show comments (UI §7).
struct TableSection: View {
    let table: DavisCore.Table
    let project: ProjectModel

    var body: some View {
        InspectorRow(label: String(localized: "Name")) {
            TextField(
                String(localized: "Table name"),
                text: Binding(
                    get: { table.name },
                    set: { rename($0) })
            )
            .textFieldStyle(.roundedBorder)
        }
        InspectorRow(label: String(localized: "Label")) {
            TextField(
                String(localized: "Label"),
                text: Binding(
                    get: { table.label },
                    set: { setLabel($0) })
            )
            .textFieldStyle(.roundedBorder)
        }
        InspectorRow(label: String(localized: "Rows")) {
            Stepper(
                value: Binding(
                    get: { table.rowCount },
                    set: { setRows($0) }), in: 0...10_000_000
            ) {
                Text("\(table.rowCount)").font(DS.Fonts.control)
            }
        }
        InspectorRow(label: String(localized: "Columns")) {
            Stepper(
                value: Binding(
                    get: { table.columns.count },
                    set: { setColumns($0) }), in: 0...1000
            ) {
                Text("\(table.columns.count)").font(DS.Fonts.control)
            }
        }
        InspectorRow(label: String(localized: "Comments")) {
            Toggle(
                String(localized: "Show column comments"),
                isOn: Binding(
                    get: { table.showComments },
                    set: { setComments($0) })
            )
            .labelsHidden()
            .toggleStyle(.checkbox)
        }
    }

    private func rename(_ name: String) {
        _ = project.perform(String(localized: "Rename Table")) { state in
            try state.rename(.table(table.id), to: name)
        }
    }

    private func setLabel(_ label: String) {
        _ = project.perform(String(localized: "Set Label"), coalesce: "table.label") { state in
            var t = try state.tableOrThrow(table.id)
            t.label = label
            state.tables[table.id] = t
        }
    }

    private func setRows(_ rows: Int) {
        _ = project.perform(String(localized: "Resize Table")) { state in
            try state.setRowCount(table: table.id, rows: rows)
        }
    }

    private func setColumns(_ count: Int) {
        _ = project.perform(String(localized: "Resize Table")) { state in
            var t = try state.tableOrThrow(table.id)
            while t.columns.count < count {
                _ = try state.addColumn(table: table.id)
                t = try state.tableOrThrow(table.id)
            }
            while t.columns.count > count {
                try state.removeColumns(table: table.id, columns: [t.columns.count - 1])
                t = try state.tableOrThrow(table.id)
            }
        }
    }

    private func setComments(_ show: Bool) {
        _ = project.perform(String(localized: "Show Column Comments")) { state in
            var t = try state.tableOrThrow(table.id)
            t.showComments = show
            state.tables[table.id] = t
        }
    }
}

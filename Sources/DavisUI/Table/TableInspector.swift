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
        let _ = project.revision
        InspectorRow(label: String(localized: "Name")) {
            if columns.count == 1, let index = columns.first, let first {
                ColumnNameField(name: first.name) { name in
                    project.perform(String(localized: "Rename Column")) { state in
                        try state.setColumnName(table: tableID, column: index, name: name)
                    }
                }
                .id(first.id)
            } else {
                TextField(String(localized: "Column name"), text: .constant("—"))
                    .textFieldStyle(.roundedBorder)
                    .disabled(true)
            }
        }
        InspectorRow(label: String(localized: "Role")) {
            InspectorPicker(
                title: String(localized: "Role"),
                selection: Binding(
                    get: { mixed(\.role) },
                    set: { setRole($0) }),
                options: (mixed(\.role) == nil ? [(nil, "—")] : []) +
                    [ColumnRole.x, .y, .z, .xError, .yError, .label, .none]
                    .map { (Optional($0), roleTitle($0)) })
        }
        if columns.count == 1, let index = columns.first, let first,
            let targetRole = first.role.errorTargetRole, let table
        {
            InspectorRow(label: String(localized: "Linked column")) {
                InspectorPicker(
                    title: String(localized: "Linked column"),
                    selection: Binding(
                        get: { first.errorTarget },
                        set: { target in
                            _ = project.perform(String(localized: "Link Error Column")) { state in
                                try state.setColumnErrorTarget(table: tableID, column: index, target: target)
                            }
                        }),
                    options: [(nil, String(localized: "Automatic"))] +
                        table.columns.filter { $0.role == targetRole }.map { (Optional($0.id), $0.name) })
            }
        }
        InspectorRow(label: String(localized: "Type")) {
            InspectorPicker(
                title: String(localized: "Type"),
                selection: Binding(
                    get: { columnType() },
                    set: { setType($0) }),
                options: [
                    ("number", String(localized: "Numeric")),
                    ("text", String(localized: "Text")),
                    ("date", String(localized: "Date & Time")),
                    ("month", String(localized: "Month")),
                    ("weekday", String(localized: "Day of Week")),
                ])
        }
        if allNumeric {
            InspectorRow(label: String(localized: "Format")) {
                InspectorPicker(
                    title: String(localized: "Format"),
                    selection: Binding(get: { numberStyle }, set: { setFormatKind($0) }),
                    options: TableNumberStyle.allCases.map { ($0, $0.title) })
            }
        }
        let digitsTitle = allNumeric ? numberStyle.digitsTitle : String(localized: "Digits")
        InspectorRow(label: digitsTitle) {
            InspectorIntegerField(
                title: digitsTitle, value: Binding(get: { digits }, set: { setDigits($0) }),
                range: numberStyle.range)
                .disabled(!allNumeric || !commonDigitUnit)
        }
        metadataField(String(localized: "Unit"), keyPath: \.unit)
        metadataField(String(localized: "Long Name"), keyPath: \.longName)
        metadataField(String(localized: "Comment"), keyPath: \.comment)
    }

    private func metadataField(_ title: String, keyPath: WritableKeyPath<Column, String>) -> some View {
        InspectorRow(label: title) {
            TextField(title, text: Binding(
                get: { mixed(keyPath) ?? "" },
                set: { value in
                    each(String(localized: "Edit Column Metadata")) {
                        try $0.editColumn(table: tableID, column: $1, keyPath: keyPath, value: value)
                    }
                }))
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

    private var allNumeric: Bool {
        guard let table, !columns.isEmpty else { return false }
        return columns.allSatisfy { index in
            if case .number = table.columns[safe: index]?.values { return true }
            return false
        }
    }

    private var numberStyle: TableNumberStyle {
        first.map { TableNumberStyle(format: $0.format) } ?? .automatic
    }

    private var digits: Int {
        first.map { TableNumberStyle.digits(for: $0.format) } ?? 6
    }

    private var commonDigitUnit: Bool {
        guard let table else { return false }
        return columns.allSatisfy {
            TableNumberStyle(format: table.columns[$0].format).countsPlaces == numberStyle.countsPlaces
        }
    }

    private func each(_ action: String, _ edit: @escaping (inout ProjectState, Int) throws -> Void) {
        _ = project.perform(action) { state in
            for index in columns { try edit(&state, index) }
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

    private func setFormatKind(_ style: TableNumberStyle) {
        each(String(localized: "Set Format")) { state, index in
            guard let current = state.tables[tableID]?.columns[safe: index]?.format else { return }
            let format = style.format(digits: TableNumberStyle.digits(for: current))
            try state.setColumnFormat(table: tableID, column: index, format: format)
        }
    }

    private func setDigits(_ n: Int) {
        each(String(localized: "Set Digits")) { state, index in
            guard let current = state.tables[tableID]?.columns[safe: index]?.format else { return }
            let format = TableNumberStyle(format: current).format(digits: n)
            try state.setColumnFormat(table: tableID, column: index, format: format)
        }
    }

}

/// Table properties (UI §7).
struct TableSection: View {
    let table: DavisCore.Table
    let project: ProjectModel
    @State private var resizeConfirmation: TableResize?

    var body: some View {
        Group { fields }
            .alert(
                String(localized: "Remove non-empty cells?"),
                isPresented: Binding(
                    get: { resizeConfirmation != nil },
                    set: { if !$0 { resizeConfirmation = nil } }),
                presenting: resizeConfirmation
            ) { resize in
                Button(String(localized: "Cancel"), role: .cancel) {}
                Button(String(localized: "Resize Table"), role: .destructive) { apply(resize) }
            } message: { _ in
                Text(String(localized: "Resizing will delete data from the table. You can undo this with Command-Z."))
            }
    }

    @ViewBuilder private var fields: some View {
        InspectorRow(label: String(localized: "Name")) {
            TextField(
                String(localized: "Table name"),
                text: Binding(
                    get: { table.name },
                    set: { rename($0) })
            )
            .textFieldStyle(.roundedBorder)
        }
        InspectorRow(label: String(localized: "Display Label")) {
            TextField(
                String(localized: "Display Label"),
                text: Binding(
                    get: { table.label },
                    set: { setLabel($0) })
            )
            .textFieldStyle(.roundedBorder)
            .help(String(localized: "The title displayed on new plots made from this table."))
        }
        InspectorRow(label: String(localized: "Rows")) {
            InspectorIntegerField(
                title: String(localized: "Rows"),
                value: Binding(
                    get: { table.rowCount },
                    set: { request(.rows(min(max($0, 0), 10_000_000))) }), range: 0...10_000_000)
        }
        InspectorRow(label: String(localized: "Columns")) {
            InspectorIntegerField(
                title: String(localized: "Columns"),
                value: Binding(
                    get: { table.columns.count },
                    set: { request(.columns(min(max($0, 0), 1000))) }), range: 0...1000)
        }
        InspectorRow(label: String(localized: "Show comment row")) {
            Toggle(
                String(localized: "Show comment row"),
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
        _ = project.perform(String(localized: "Set Display Label"), coalesce: "table.label.\(table.id)") { state in
            var t = try state.tableOrThrow(table.id)
            t.label = label
            state.tables[table.id] = t
        }
    }

    private func request(_ resize: TableResize) {
        if resize.discardsData(from: table) {
            resizeConfirmation = resize
        } else {
            apply(resize)
        }
    }

    private func apply(_ resize: TableResize) {
        _ = project.perform(String(localized: "Resize Table")) { state in
            try resize.apply(to: &state, table: table.id)
        }
    }

    private func setComments(_ show: Bool) {
        _ = project.perform(String(localized: "Show comment row")) { state in
            try state.setTableShowsComments(table: table.id, show: show)
        }
    }
}

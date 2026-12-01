import DavisCore
import SwiftUI

/// The table sheets of UI §13: Sort, Table Dimensions, Go to Cell.
struct TableSheets: View {
    let request: SheetRequest
    let tableID: UUID
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel
    @Environment(\.dismiss) private var dismiss

    private var table: DavisCore.Table? { project.state.tables[tableID] }

    var body: some View {
        switch request.kind {
        case .sort:
            SortSheet(tableID: tableID, workspace: workspace, project: project)
        case .dimensions:
            DimensionsSheet(tableID: tableID, project: project)
        case .goToCell:
            GoToCellSheet(tableID: tableID, workspace: workspace, project: project)
        case .prepare(let selection):
            PreparationSheet(selection: selection, project: project)
        }
    }
}

/// Sort (columns, order, leading column) — UI §13.
struct SortSheet: View {
    let tableID: UUID
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel
    @Environment(\.dismiss) private var dismiss

    @State private var key = 0
    @State private var ascending = true
    @State private var wholeTable = false

    private var table: DavisCore.Table? { project.state.tables[tableID] }

    var body: some View {
        let columns = table?.columns ?? []
        VStack(alignment: .leading, spacing: DS.Space.m) {
            Text(String(localized: "Sort"))
                .font(DS.Fonts.section)
            Toggle(
                String(localized: "Sort the whole table"),
                isOn: $wholeTable
            )
            .toggleStyle(.checkbox)
            InspectorRow(label: String(localized: "Sort by")) {
                Picker(
                    String(localized: "Sort by"), selection: $key
                ) {
                    ForEach(columns.indices, id: \.self) { index in
                        Text(columns[index].name).tag(index)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }
            Picker(String(localized: "Order"), selection: $ascending) {
                Text(String(localized: "Ascending")).tag(true)
                Text(String(localized: "Descending")).tag(false)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            HStack {
                Spacer()
                Button(String(localized: "Cancel")) { dismiss() }
                Button(String(localized: "Sort")) { sort() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(DS.Space.xl)
        .frame(width: 320)
    }

    private func sort() {
        guard let table else { return }
        let selected =
            workspace.tableSelection?.columnSet(limit: table.columns.count)
            .sorted() ?? []
        let indexes =
            wholeTable || selected.isEmpty
            ? Array(table.columns.indices) : selected
        _ = project.perform(String(localized: "Sort")) { state in
            try state.sort(
                table: tableID, columns: indexes, by: key,
                ascending: ascending, together: true)
        }
        dismiss()
    }
}

/// Table Dimensions: rows and columns (UI §13).
struct DimensionsSheet: View {
    let tableID: UUID
    let project: ProjectModel
    @Environment(\.dismiss) private var dismiss

    @State private var rows = 0
    @State private var columns = 0

    private var table: DavisCore.Table? { project.state.tables[tableID] }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.m) {
            Text(String(localized: "Table Dimensions"))
                .font(DS.Fonts.section)
            InspectorRow(label: String(localized: "Rows")) {
                TextField("", value: $rows, format: .number)
                    .textFieldStyle(.roundedBorder)
            }
            InspectorRow(label: String(localized: "Columns")) {
                TextField("", value: $columns, format: .number)
                    .textFieldStyle(.roundedBorder)
            }
            HStack {
                Spacer()
                Button(String(localized: "Cancel")) { dismiss() }
                Button(String(localized: "Apply")) { apply() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(DS.Space.xl)
        .frame(width: 280)
        .onAppear {
            rows = table?.rowCount ?? 0
            columns = table?.columns.count ?? 0
        }
    }

    private func apply() {
        _ = project.perform(String(localized: "Change Dimensions")) { state in
            try state.setRowCount(table: tableID, rows: max(0, rows))
            var t = try state.tableOrThrow(tableID)
            while t.columns.count < max(0, columns) {
                _ = try state.addColumn(table: tableID)
                t = try state.tableOrThrow(tableID)
            }
            while t.columns.count > max(0, columns) {
                try state.removeColumns(
                    table: tableID, columns: [t.columns.count - 1])
                t = try state.tableOrThrow(tableID)
            }
        }
        dismiss()
    }
}

/// Go to Cell: row and column fields (UI §13).
struct GoToCellSheet: View {
    let tableID: UUID
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel
    @Environment(\.dismiss) private var dismiss

    @State private var row = 1
    @State private var column = 1

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.m) {
            Text(String(localized: "Go to Cell"))
                .font(DS.Fonts.section)
            InspectorRow(label: String(localized: "Row")) {
                TextField("", value: $row, format: .number)
                    .textFieldStyle(.roundedBorder)
            }
            InspectorRow(label: String(localized: "Column")) {
                TextField("", value: $column, format: .number)
                    .textFieldStyle(.roundedBorder)
            }
            HStack {
                Spacer()
                Button(String(localized: "Cancel")) { dismiss() }
                Button(String(localized: "Go")) { go() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(DS.Space.xl)
        .frame(width: 280)
    }

    private func go() {
        let rows = project.state.tables[tableID]?.rowCount ?? 0
        let columns = project.state.tables[tableID]?.columns.count ?? 0
        let point = GridPoint(
            row: min(max(row - 1, 0), max(rows - 1, 0)),
            column: min(max(column - 1, 0), max(columns - 1, 0)))
        workspace.tableActions?.scrollTo(point)
        dismiss()
    }
}

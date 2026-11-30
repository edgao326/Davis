import AppKit
import DavisCore
import Foundation

/// Bridges `ProjectState.Table` to the grid (architecture §10). Every edit is
/// a `session.perform` with a readable action name; cell typing coalesces.
public final class TableGridAdapter: GridAdapter {
    public let tableID: UUID
    public let project: ProjectModel
    public weak var workspace: WorkspaceModel?
    public weak var grid: GridContainerView?

    public init(tableID: UUID, project: ProjectModel, workspace: WorkspaceModel) {
        self.tableID = tableID
        self.project = project
        self.workspace = workspace
    }

    private var table: DavisCore.Table? { project.state.tables[tableID] }

    // MARK: - GridDataSource

    public var rowCount: Int { table?.rowCount ?? 0 }
    public var columnCount: Int { table?.columns.count ?? 0 }
    public var showsComments: Bool { table?.showComments ?? false }

    public func header(_ column: Int) -> GridColumnHeader {
        guard let c = table?.columns[safe: column] else {
            return GridColumnHeader(name: "", meta: "")
        }
        return GridColumnHeader(
            name: c.name,
            meta: metaLine(of: c),
            comment: c.comment,
            unit: c.unit,
            longName: c.longName,
            role: roleKind(of: c.role),
            isDerived: c.source != .user,
            width: width(of: column))
    }

    private func metaLine(of column: Column) -> String {
        let role: String
        switch column.role {
        case .x: role = "X"
        case .y: role = "Y"
        case .z: role = "Z"
        case .xError: role = "xErr"
        case .yError: role = "yErr"
        case .label: role = "Lbl"
        case .none: role = ""
        }
        let type: String
        switch column.values {
        case .number: type = ""
        case .date: type = String(localized: "Date")
        case .text: type = String(localized: "Text")
        }
        return [role, type].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func roleKind(of role: ColumnRole) -> ColumnRoleKind {
        switch role {
        case .x: return .x
        case .y: return .y
        case .z: return .z
        case .xError: return .xError
        case .yError: return .yError
        case .label: return .label
        case .none: return .none
        }
    }

    public func text(row: Int, column: Int) -> String {
        guard row >= 0, let c = table?.columns[safe: column] else { return "" }
        switch c.values {
        case .number(let a), .date(let a):
            guard row < a.count else { return "" }
            return CellFormatter.display(a[row], format: c.format)
        case .text(let a):
            return row < a.count ? a[row] : ""
        }
    }

    /// The clipboard/edit variant (ASCII minus).
    public func editableText(row: Int, column: Int) -> String {
        guard row >= 0, let c = table?.columns[safe: column] else { return "" }
        switch c.values {
        case .number(let a), .date(let a):
            guard row < a.count else { return "" }
            return CellFormatter.editable(a[row], format: c.format)
        case .text(let a):
            return row < a.count ? a[row] : ""
        }
    }

    public func cellStyle(row: Int, column: Int) -> GridCellStyle {
        guard let c = table?.columns[safe: column] else { return GridCellStyle() }
        return GridCellStyle(
            alignment: {
                if case .text = c.values { return .leading }
                return .trailing
            }(),
            masked: c.masked.contains(row),
            readOnly: c.source != .user)
    }

    public func width(of column: Int) -> CGFloat {
        CGFloat(table?.columns[safe: column]?.width ?? Double(DS.Size.gridColumn))
    }

    // MARK: - GridDelegate

    public func grid(
        _ g: GridContainerView, commit text: String, row: Int, column: Int
    ) -> Bool {
        let result = project.perform(
            String(localized: "Edit Cell"), coalesce: "cell.\(column)"
        ) { state in
            try state.setCell(table: tableID, column: column, row: row, text: text)
        }
        if case .failure(let error) = result {
            workspace?.hint = error.message
            return false
        }
        return true
    }

    public func grid(_ g: GridContainerView, isEditable column: Int) -> Bool {
        table?.columns[safe: column]?.source == .user
    }

    public func grid(
        _ g: GridContainerView, paste rows: [[String]], at origin: GridPoint
    ) {
        _ = project.perform(String(localized: "Paste")) { state in
            try state.paste(
                table: tableID, at: (row: origin.row, column: origin.column),
                rows: rows)
        }
    }

    public func grid(_ g: GridContainerView, paste text: String, at origin: GridPoint, transposed: Bool) {
        let parsed = GridClipboard.tableRows(text)
        guard !parsed.isEmpty else { return }
        let rows = transposed ? GridClipboard.transpose(parsed) : parsed
        let result = project.perform(String(localized: "Paste")) { state in
            try TableClipboard.paste(rows, into: &state, table: tableID, at: origin, detectHeader: !transposed)
        }
        if case .failure(let error) = result { workspace?.hint = error.message }
    }

    public func gridDeleteSelection(_ g: GridContainerView) {
        guard let table else { return }
        let selection = workspace?.tableSelection ?? g.selection
        let columns = Array(selection.columnSet(limit: table.columns.count))
        let rows = selection.rowSet(limit: table.rowCount)
        guard let lo = rows.min(), let hi = rows.max() else { return }
        _ = project.perform(String(localized: "Clear")) { state in
            try state.clear(table: tableID, rows: lo..<(hi + 1), columns: columns)
        }
    }

    /// The selection as TSV with ASCII numbers (cut/copy).
    public func copyText(of selection: GridSelection) -> String {
        guard let table else { return "" }
        return GridClipboard.copy(
            selection, rows: table.rowCount, columns: table.columns.count
        ) { r, c in
            editableText(row: r, column: c)
        }
    }

    public func gridSelectionChanged(_ g: GridContainerView) {
        guard let workspace else { return }
        workspace.tableSelection = g.selection
        workspace.tableStatisticsSelections[tableID] = g.selection
    }

    /// Selection statistics for the status bar's right slot (UI §7): numeric,
    /// unmasked, non-empty cells only.
    public func statistics(of selection: GridSelection) -> SelectionStatistics? {
        guard let table else { return nil }
        return Self.statistics(of: selection, in: table)
    }

    static func statistics(of selection: GridSelection, in table: Table) -> SelectionStatistics? {
        let rows = selection.rowSet(limit: table.rowCount)
        var values: [Double] = []
        for column in selection.columnSet(limit: table.columns.count) {
            let c = table.columns[column]
            guard case .number(let numbers) = c.values else { continue }
            for row in rows {
                guard row < numbers.count, !c.masked.contains(row),
                    !numbers[row].isNaN
                else { continue }
                values.append(numbers[row])
            }
        }
        return SelectionStatistics(values: values)
    }

    public func grid(
        _ g: GridContainerView, resize column: Int, to width: CGFloat
    ) {
        _ = project.perform(
            String(localized: "Resize Column"), coalesce: "width.\(column)"
        ) { state in
            try state.setColumnWidth(
                table: tableID, column: column, width: Double(width))
        }
    }

    public func gridAddColumn(_ g: GridContainerView) {
        _ = CommandRunner.run("table.addColumn")
    }
}

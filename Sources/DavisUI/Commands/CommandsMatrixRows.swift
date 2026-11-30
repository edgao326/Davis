import DavisCore
import Foundation

/// SciDAVis matrix row and column editing on the grid selection: insert
/// empty rows or columns before it, delete it, clear it.
extension CommandDefinitions {
    static func matrixRowCommands(into r: CommandRegistry) {
        let needsRows = CommandAvailability.disabled(String(localized: "Select matrix rows or cells."))
        let needsColumns = CommandAvailability.disabled(String(localized: "Select matrix columns or cells."))
        let needsCells = CommandAvailability.disabled(String(localized: "Select matrix cells."))
        func register(
            _ id: String, _ title: String, section: Int? = nil, _ disabled: CommandAvailability,
            accepts: @escaping (GridSelection) -> Bool,
            _ edit: @escaping (inout ProjectState, UUID, _ rows: Range<Int>, _ columns: Range<Int>, IndexSet, IndexSet) throws -> Void
        ) {
            r.register(
                AppCommand(
                    id: id, title: title, menuPath: ["Matrix"], section: section ?? 4,
                    isEnabled: { ctx in
                        guard activeMatrix(ctx) != nil else { return needsMatrix }
                        guard let s = ctx.workspace.matrixSelection, accepts(s) else { return disabled }
                        return .enabled
                    },
                    run: { ctx in
                        guard let id = activeMatrix(ctx), let m = ctx.state.matrices[id],
                            let s = ctx.workspace.matrixSelection, accepts(s)
                        else { return }
                        let b = s.bounds(rows: m.rows, columns: m.columns)
                        let rows = s.rowSet(limit: m.rows)
                        let columns = s.columnSet(limit: m.columns)
                        _ = ctx.project.perform(title) { state in
                            try edit(&state, id, b.rows, b.columns, rows, columns)
                        }
                    }))
        }
        func rowsSelected(_ s: GridSelection) -> Bool {
            switch s {
            case .rows, .cells: return true
            case .columns, .all: return false
            }
        }
        func columnsSelected(_ s: GridSelection) -> Bool {
            switch s {
            case .columns, .cells: return true
            case .rows, .all: return false
            }
        }
        register("matrix.insertRows", String(localized: "Insert Rows"), needsRows, accepts: rowsSelected) {
            state, id, rows, _, _, _ in
            try state.insertMatrixRows(matrix: id, at: rows.lowerBound, count: rows.count)
        }
        register("matrix.deleteRows", String(localized: "Delete Rows"), needsRows, accepts: rowsSelected) {
            state, id, _, _, rows, _ in
            try state.deleteMatrixRows(matrix: id, rows: rows)
        }
        register(
            "matrix.insertColumns", String(localized: "Insert Columns"), needsColumns,
            accepts: columnsSelected
        ) { state, id, _, columns, _, _ in
            try state.insertMatrixColumns(matrix: id, at: columns.lowerBound, count: columns.count)
        }
        register(
            "matrix.deleteColumns", String(localized: "Delete Columns"), needsColumns,
            accepts: columnsSelected
        ) { state, id, _, _, _, columns in
            try state.deleteMatrixColumns(matrix: id, columns: columns)
        }
        register("matrix.clear", String(localized: "Clear"), needsCells, accepts: { _ in true }) {
            state, id, rows, columns, _, _ in
            for row in rows {
                for column in columns {
                    try state.setMatrixCell(matrix: id, row: row, column: column, value: .nan)
                }
            }
        }
    }
}

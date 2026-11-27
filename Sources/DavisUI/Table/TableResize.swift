import DavisCore
import Foundation

enum TableResize {
    case rows(Int), columns(Int)

    func discardsData(from table: Table) -> Bool {
        switch self {
        case .rows(let count):
            return table.columns.contains { $0.values.hasEntries(from: count) }
        case .columns(let count):
            return table.columns.dropFirst(count).contains { $0.values.hasEntries() }
        }
    }

    func apply(to state: inout ProjectState, table id: UUID) throws {
        switch self {
        case .rows(let rows):
            try state.setRowCount(table: id, rows: rows)
        case .columns(let count):
            let current = try state.tableOrThrow(id).columns.count
            if count < current {
                try state.removeColumns(table: id, columns: Array(count..<current))
            } else {
                for _ in current..<count { try state.addColumn(table: id) }
            }
        }
    }
}

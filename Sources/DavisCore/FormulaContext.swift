import DavisFormula
import Foundation

/// The `EvaluationContext` of a formula over a `ProjectState`: `col("x")` and bare
/// column names resolve in the current table, `cell(i,j)` in the current matrix.
struct CoreFormulaContext: EvaluationContext {
    let state: ProjectState
    let table: UUID
    let matrix: UUID?
    let row: Int
    let column: Int
    let rowCount: Int

    func variable(_ name: String) -> Double? {
        if let matrixID = matrix, let m = state.matrices[matrixID] {
            switch name {
            case "i": return Double(row)
            case "j": return Double(column)
            case "x":
                return m.xFrom + (m.xTo - m.xFrom) * Double(column) / Double(max(m.columns - 1, 1))
            case "y":
                return m.yFrom + (m.yTo - m.yFrom) * Double(row) / Double(max(m.rows - 1, 1))
            case "rows": return Double(m.rows)
            case "cols": return Double(m.columns)
            default: return nil
            }
        }
        switch name {
        case "i": return Double(row)
        case "n": return Double(rowCount)
        default: return nil
        }
    }

    func column(named name: String, row: Int) -> ColumnLookup {
        Self.lookup(state: state, table: table, name: name, row: row)
    }

    func tableColumn(table: String, column: String, row: Int) -> ColumnLookup {
        guard let id = state.tables.values.first(where: { $0.name == table })?.id else {
            return .missing
        }
        return Self.lookup(state: state, table: id, name: column, row: row)
    }

    func cell(i: Int, j: Int) -> Double {
        guard let id = matrix, let m = state.matrices[id],
            i >= 1, j >= 1, i <= m.rows, j <= m.columns
        else { return .nan }
        return m.value(row: i - 1, column: j - 1) ?? .nan
    }

    static func lookup(state: ProjectState, table: UUID, name: String, row: Int) -> ColumnLookup {
        guard let t = state.tables[table], let c = t.columns.first(where: { $0.name == name }) else {
            return .missing
        }
        guard row >= 1, row <= t.rowCount else { return .number(.nan) }
        switch c.values {
        case .number(let a), .date(let a): return .number(a.indices.contains(row - 1) ? a[row - 1] : .nan)
        case .text: return .text
        }
    }
}

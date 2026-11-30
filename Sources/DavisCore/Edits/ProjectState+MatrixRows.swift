import Foundation

/// SciDAVis matrix row and column editing: insert empty rows or columns
/// before an index, delete a set of them. Default 1…n coordinates follow the
/// new size; custom coordinates are kept.
extension ProjectState {
    public mutating func insertMatrixRows(matrix id: UUID, at index: Int, count: Int) throws {
        var m = try matrixOrThrow(id)
        guard count > 0, (0...m.rows).contains(index) else {
            throw EditError("Rows can only be inserted inside the matrix.")
        }
        guard Matrix.cellCount(rows: m.rows + count, columns: m.columns) != nil else {
            throw EditError("The matrix would be too large.")
        }
        let blank = [Double](repeating: .nan, count: count * m.columns)
        m.values.insert(contentsOf: blank, at: index * m.columns)
        if m.yFrom == 1, m.yTo == Double(m.rows) { m.yTo = Double(m.rows + count) }
        m.rows += count
        m.revision += 1
        matrices[id] = m
    }

    public mutating func deleteMatrixRows(matrix id: UUID, rows: IndexSet) throws {
        var m = try matrixOrThrow(id)
        let doomed = rows.filter { $0 >= 0 && $0 < m.rows }
        guard !doomed.isEmpty else { throw EditError("Select the rows to delete.") }
        guard doomed.count < m.rows else { throw EditError("A matrix needs at least one row.") }
        let doomedSet = Set(doomed)
        var values: [Double] = []
        values.reserveCapacity((m.rows - doomed.count) * m.columns)
        for r in 0..<m.rows where !doomedSet.contains(r) {
            values.append(contentsOf: m.values[(r * m.columns)..<((r + 1) * m.columns)])
        }
        if m.yFrom == 1, m.yTo == Double(m.rows) { m.yTo = Double(m.rows - doomed.count) }
        m.values = values
        m.rows -= doomed.count
        m.revision += 1
        matrices[id] = m
    }

    public mutating func insertMatrixColumns(matrix id: UUID, at index: Int, count: Int) throws {
        var m = try matrixOrThrow(id)
        guard count > 0, (0...m.columns).contains(index) else {
            throw EditError("Columns can only be inserted inside the matrix.")
        }
        let newColumns = m.columns + count
        guard Matrix.cellCount(rows: m.rows, columns: newColumns) != nil else {
            throw EditError("The matrix would be too large.")
        }
        var values: [Double] = []
        values.reserveCapacity(m.rows * newColumns)
        let blank = [Double](repeating: .nan, count: count)
        for r in 0..<m.rows {
            let row = m.values[(r * m.columns)..<((r + 1) * m.columns)]
            values.append(contentsOf: row.prefix(index))
            values.append(contentsOf: blank)
            values.append(contentsOf: row.dropFirst(index))
        }
        if m.xFrom == 1, m.xTo == Double(m.columns) { m.xTo = Double(newColumns) }
        m.values = values
        m.columns = newColumns
        m.revision += 1
        matrices[id] = m
    }

    public mutating func deleteMatrixColumns(matrix id: UUID, columns: IndexSet) throws {
        var m = try matrixOrThrow(id)
        let doomed = Set(columns.filter { $0 >= 0 && $0 < m.columns })
        guard !doomed.isEmpty else { throw EditError("Select the columns to delete.") }
        guard doomed.count < m.columns else { throw EditError("A matrix needs at least one column.") }
        var values: [Double] = []
        values.reserveCapacity(m.rows * (m.columns - doomed.count))
        for r in 0..<m.rows {
            for c in 0..<m.columns where !doomed.contains(c) {
                values.append(m.values[r * m.columns + c])
            }
        }
        if m.xFrom == 1, m.xTo == Double(m.columns) { m.xTo = Double(m.columns - doomed.count) }
        m.values = values
        m.columns -= doomed.count
        m.revision += 1
        matrices[id] = m
    }
}

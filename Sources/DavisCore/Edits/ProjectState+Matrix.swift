import DavisNumerics
import Foundation

extension ProjectState {
    private func matrixOrThrow(_ id: UUID) throws -> Matrix {
        guard let m = matrices[id] else { throw EditError("That matrix does not exist.") }
        guard Matrix.cellCount(rows: m.rows, columns: m.columns) == m.values.count else {
            throw EditError("Matrix data does not match its dimensions.")
        }
        return m
    }

    private func checkCell(_ m: Matrix, row: Int, column: Int) throws {
        guard row >= 0, row < m.rows, column >= 0, column < m.columns else {
            throw EditError("That matrix cell does not exist.")
        }
    }

    public mutating func setMatrixCell(
        matrix id: UUID, row: Int, column: Int,
        value: Double
    ) throws {
        var m = try matrixOrThrow(id)
        try checkCell(m, row: row, column: column)
        m.values[row * m.columns + column] = value
        m.revision += 1
        matrices[id] = m
    }

    public mutating func setMatrixSize(matrix id: UUID, rows: Int, columns: Int) throws {
        var m = try matrixOrThrow(id)
        guard rows > 0, columns > 0 else {
            throw EditError("A matrix needs at least one row and one column.")
        }
        guard let count = Matrix.cellCount(rows: rows, columns: columns) else {
            throw EditError("The matrix dimensions are too large.")
        }
        var v = [Double](repeating: .nan, count: count)
        for r in 0..<min(rows, m.rows) {
            for c in 0..<min(columns, m.columns) {
                v[r * columns + c] = m.values[r * m.columns + c]
            }
        }
        m.rows = rows
        m.columns = columns
        m.values = v
        m.xTo = Double(columns)
        m.yTo = Double(rows)
        m.revision += 1
        matrices[id] = m
    }

    public mutating func setMatrixCoordinates(
        matrix id: UUID, xFrom: Double, xTo: Double,
        yFrom: Double, yTo: Double
    ) throws {
        var m = try matrixOrThrow(id)
        guard xFrom < xTo, yFrom < yTo else {
            throw EditError("Matrix coordinates must increase.")
        }
        m.xFrom = xFrom
        m.xTo = xTo
        m.yFrom = yFrom
        m.yTo = yTo
        matrices[id] = m
    }

    public mutating func setMatrixFormat(matrix id: UUID, format: ColumnFormat) throws {
        var m = try matrixOrThrow(id)
        m.format = format
        m.revision += 1
        matrices[id] = m
    }

    public mutating func transpose(matrix id: UUID) throws {
        var m = try matrixOrThrow(id)
        var v = [Double](repeating: 0, count: m.values.count)
        for r in 0..<m.rows {
            for c in 0..<m.columns {
                v[c * m.rows + r] = m.values[r * m.columns + c]
            }
        }
        m.values = v
        swap(&m.rows, &m.columns)
        swap(&m.xTo, &m.yTo)
        m.revision += 1
        matrices[id] = m
    }

    public mutating func mirrorHorizontally(matrix id: UUID) throws {
        var m = try matrixOrThrow(id)
        for r in 0..<m.rows {
            for c in 0..<(m.columns / 2) {
                m.values.swapAt(
                    r * m.columns + c,
                    r * m.columns + m.columns - 1 - c)
            }
        }
        m.revision += 1
        matrices[id] = m
    }

    public mutating func mirrorVertically(matrix id: UUID) throws {
        var m = try matrixOrThrow(id)
        for r in 0..<(m.rows / 2) {
            for c in 0..<m.columns {
                m.values.swapAt(
                    r * m.columns + c,
                    (m.rows - 1 - r) * m.columns + c)
            }
        }
        m.revision += 1
        matrices[id] = m
    }

    public mutating func invert(matrix id: UUID) throws {
        let m = try matrixOrThrow(id)
        guard m.rows == m.columns,
            let inv = LinearAlgebra.inverse(
                Matrix2D(rows: m.rows, columns: m.columns, values: m.values))
        else {
            throw EditError("This matrix cannot be inverted.")
        }
        matrices[id]?.values = inv.values
        matrices[id]?.revision += 1
    }

    public func determinant(matrix id: UUID) throws -> Double {
        let m = try matrixOrThrow(id)
        guard m.rows == m.columns else {
            throw EditError("Only a square matrix has a determinant.")
        }
        return LinearAlgebra.determinant(
            Matrix2D(rows: m.rows, columns: m.columns, values: m.values))
    }

    @discardableResult
    public mutating func matrixToTable(matrix id: UUID, name: String? = nil) throws -> UUID {
        let m = try matrixOrThrow(id)
        let table = try addTable(name: name ?? m.name, rows: m.rows, columns: m.columns)
        for c in 0..<m.columns {
            for r in 0..<m.rows {
                try setCell(
                    table: table, column: c, row: r,
                    text: String(m.values[r * m.columns + c]))
            }
        }
        return table
    }

    @discardableResult
    public mutating func tableToMatrix(table id: UUID, name: String? = nil) throws -> UUID {
        guard let t = tables[id] else { throw EditError("That table does not exist.") }
        guard !t.columns.isEmpty else { throw EditError("The table has no columns.") }
        var v: [Double] = []
        for r in 0..<t.rowCount {
            for column in t.columns {
                guard case .number(let a) = column.values, a.indices.contains(r) else {
                    throw EditError("Only numeric columns can become a matrix.")
                }
                v.append(a[r])
            }
        }
        let matrix = try addMatrix(
            name: name ?? t.name, rows: t.rowCount,
            columns: t.columns.count)
        matrices[matrix]?.values = v
        matrices[matrix]?.revision += 1
        return matrix
    }
}

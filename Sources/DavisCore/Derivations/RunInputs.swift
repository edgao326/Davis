import Foundation

extension DerivationEngine {
    /// x, y and optional yError values a `DataRange` selects, skipping rows that
    /// are empty (NaN) or masked in any used column, then `rows` and
    /// `xMin`/`xMax`. `x == nil` means the 1-based row number.
    static func resolve(
        _ state: ProjectState, _ range: DataRange,
        names: [UUID: String], rowSelection: RowSet? = nil
    ) throws -> CurveData {
        guard let table = state.tables[range.table] else {
            throw EditError("The input table no longer exists.")
        }
        func numbers(_ id: UUID) throws -> [Double] {
            guard let column = table.columns.first(where: { $0.id == id }) else {
                throw EditError("Column '\(names[id] ?? "?")' no longer exists.")
            }
            switch column.values {
            case .number(let a), .date(let a):
                return a
            case .text:
                throw EditError("Column '\(column.name)' is not numeric.")
            }
        }
        let y = try numbers(range.y)
        let x = try range.x.map { try numbers($0) }
        let yError = try range.yError.map { try numbers($0) }
        func masked(_ id: UUID?) -> RowSet {
            guard let id,
                let column = table.columns.first(where: { $0.id == id })
            else { return RowSet() }
            return column.masked
        }
        let masks = [masked(range.x), masked(range.y), masked(range.yError)]
        var data = CurveData(x: [], y: [], yError: yError == nil ? nil : [])
        for row in y.indices {
            if let rows = range.rows, !rows.contains(row) { continue }
            if let rowSelection, !rowSelection.contains(row) { continue }
            let xValue = x?[row] ?? Double(row + 1)
            if xValue.isFinite {
                if let min = range.xMin, xValue < min { continue }
                if let max = range.xMax, xValue > max { continue }
            }
            data.consideredRows += 1
            guard xValue.isFinite, y[row].isFinite,
                !masks.contains(where: { $0.contains(row) }),
                yError?[row].isFinite ?? true
            else { continue }
            data.sourceRows.append(row)
            data.x.append(xValue)
            data.y.append(y[row])
            if let e = yError { data.yError?.append(e[row]) }
        }
        return data
    }

    struct CurveData {
        var x: [Double]
        var y: [Double]
        var yError: [Double]?
        var sourceRows: [Int] = []
        var consideredRows = 0
    }

    /// A numeric column's values, or the matching "no longer exists" error.
    static func numeric(
        _ state: ProjectState, table: UUID, column id: UUID,
        names: [UUID: String]
    ) throws -> [Double] {
        guard let t = state.tables[table] else {
            throw EditError("The input table no longer exists.")
        }
        guard let column = t.columns.first(where: { $0.id == id }) else {
            throw EditError("Column '\(names[id] ?? "?")' no longer exists.")
        }
        guard case .number(let a) = column.values else {
            throw EditError("Column '\(column.name)' is not numeric.")
        }
        return a
    }

    /// Writes output columns, resizing the output table as needed and bumping
    /// column revisions.
    static func writeOutputs(
        _ state: inout ProjectState, _ target: OutputTarget,
        _ values: [ColumnValues]
    ) {
        guard let tableID = target.tableID, var table = state.tables[tableID] else { return }
        let rows = values.map { $0.count }.max() ?? 0
        if table.rowCount != rows {
            table.rowCount = rows
            for index in table.columns.indices {
                table.columns[index].values = resized(table.columns[index].values, count: rows)
            }
        }
        for (index, columnID) in target.columns.enumerated() {
            guard index < values.count,
                let ci = table.columns.firstIndex(where: { $0.id == columnID })
            else { continue }
            table.columns[ci].values = resized(values[index], count: rows)
            table.columns[ci].revision += 1
        }
        state.tables[tableID] = table
    }

    static func resized(_ values: ColumnValues, count: Int) -> ColumnValues {
        switch values {
        case .number(var a):
            if a.count < count { a += [Double](repeating: .nan, count: count - a.count) }
            return .number(Array(a.prefix(count)))
        case .date(var a):
            if a.count < count { a += [Double](repeating: .nan, count: count - a.count) }
            return .date(Array(a.prefix(count)))
        case .text(var a):
            if a.count < count { a += [String](repeating: "", count: count - a.count) }
            return .text(Array(a.prefix(count)))
        }
    }
}

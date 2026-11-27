import DavisNumerics
import Foundation

extension ProjectState {
    public func tableOrThrow(_ id: UUID) throws -> Table {
        guard let table = tables[id] else { throw EditError("That table does not exist.") }
        return table
    }

    public func checkColumn(_ table: Table, _ column: Int) throws {
        guard column >= 0 && column < table.columns.count else {
            throw EditError("That column does not exist.")
        }
    }

    public func checkRow(_ table: Table, _ row: Int) throws {
        guard row >= 0 && row < table.rowCount else {
            throw EditError("That row does not exist.")
        }
    }

    public static func setOne(_ values: inout ColumnValues, row: Int, text: String) throws {
        switch values {
        case .number(var array):
            guard let value = Double(text) else {
                if text.isEmpty {
                    array[row] = .nan
                    values = .number(array)
                    return
                }
                throw EditError("“\(text)” is not a number.")
            }
            array[row] = value
            values = .number(array)
        case .date(var array):
            guard let value = Double(text) else {
                if text.isEmpty {
                    array[row] = .nan
                    values = .date(array)
                    return
                }
                throw EditError("“\(text)” is not a date.")
            }
            array[row] = value
            values = .date(array)
        case .text(var array):
            array[row] = text
            values = .text(array)
        }
    }

    public static func emptyValues(like values: ColumnValues, count: Int) -> ColumnValues {
        switch values {
        case .number: return .number([Double](repeating: .nan, count: count))
        case .date: return .date([Double](repeating: .nan, count: count))
        case .text: return .text([String](repeating: "", count: count))
        }
    }

    public static func resized(_ values: ColumnValues, count: Int) -> ColumnValues {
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

    public mutating func setCell(table id: UUID, column: Int, row: Int, text: String) throws {
        var table = try tableOrThrow(id)
        try checkColumn(table, column)
        try checkRow(table, row)
        guard case .user = table.columns[column].source else {
            throw EditError("This column is calculated and cannot be edited.")
        }
        try Self.setOne(&table.columns[column].values, row: row, text: text)
        table.columns[column].revision += 1
        tables[id] = table
    }

    public mutating func setValues(table id: UUID, column: Int, values: [Double]) throws {
        var table = try tableOrThrow(id)
        try checkColumn(table, column)
        guard values.count == table.rowCount else {
            throw EditError("The number of values does not match the table.")
        }
        table.columns[column].values = .number(values)
        table.columns[column].revision += 1
        tables[id] = table
    }

    public mutating func paste(
        table id: UUID, at origin: (row: Int, column: Int),
        rows: [[String]]
    ) throws {
        var table = try tableOrThrow(id)
        guard origin.row >= 0, origin.column >= 0, !rows.isEmpty else {
            throw EditError("There is nothing to paste.")
        }
        let neededColumns = origin.column + (rows.map { $0.count }.max() ?? 0)
        let neededRows = origin.row + rows.count
        var names = Set(table.columns.map(\.name))
        while table.columns.count < neededColumns {
            let name = Naming.availableColumnName(startingAt: table.columns.count, existing: names)
            names.insert(name)
            table.columns.append(
                Column(
                    id: UUID(),
                    name: name,
                    values: .number([Double](repeating: .nan, count: table.rowCount))))
        }
        if neededRows > table.rowCount { grow(&table, to: neededRows) }
        for (r, rowValues) in rows.enumerated() {
            for (c, text) in rowValues.enumerated() {
                try Self.setOne(
                    &table.columns[origin.column + c].values,
                    row: origin.row + r, text: text)
                table.columns[origin.column + c].revision += 1
            }
        }
        tables[id] = table
    }

    public func uniqueColumnName(in table: Table, base: String) -> String {
        Naming.unique(base, existing: Set(table.columns.map { $0.name }))
    }

    public mutating func grow(_ table: inout Table, to rows: Int) {
        for i in table.columns.indices {
            table.columns[i].values = Self.resized(table.columns[i].values, count: rows)
        }
        table.rowCount = rows
    }

    public mutating func clear(
        table id: UUID, rows: Range<Int>? = nil,
        columns: [Int]? = nil
    ) throws {
        var table = try tableOrThrow(id)
        let rowRange = rows ?? 0..<table.rowCount
        for column in columns ?? Array(table.columns.indices) {
            try checkColumn(table, column)
            for row in rowRange {
                try checkRow(table, row)
                switch table.columns[column].values {
                case .number(var a):
                    a[row] = .nan
                    table.columns[column].values = .number(a)
                case .date(var a):
                    a[row] = .nan
                    table.columns[column].values = .date(a)
                case .text(var a):
                    a[row] = ""
                    table.columns[column].values = .text(a)
                }
            }
            table.columns[column].revision += 1
        }
        tables[id] = table
    }

    public mutating func insertRows(table id: UUID, at index: Int, count: Int) throws {
        var table = try tableOrThrow(id)
        guard index >= 0, index <= table.rowCount, count > 0 else {
            throw EditError("The rows cannot be inserted there.")
        }
        for c in table.columns.indices {
            switch table.columns[c].values {
            case .number(var a):
                a.insert(contentsOf: [Double](repeating: .nan, count: count), at: index)
                table.columns[c].values = .number(a)
            case .date(var a):
                a.insert(contentsOf: [Double](repeating: .nan, count: count), at: index)
                table.columns[c].values = .date(a)
            case .text(var a):
                a.insert(contentsOf: [String](repeating: "", count: count), at: index)
                table.columns[c].values = .text(a)
            }
            table.columns[c].revision += 1
        }
        table.rowCount += count
        tables[id] = table
    }

    public mutating func removeRows(table id: UUID, rows range: Range<Int>) throws {
        var table = try tableOrThrow(id)
        guard range.lowerBound >= 0, range.upperBound <= table.rowCount,
            !range.isEmpty
        else {
            throw EditError("Those rows do not exist.")
        }
        for c in table.columns.indices {
            switch table.columns[c].values {
            case .number(var a):
                a.removeSubrange(range)
                table.columns[c].values = .number(a)
            case .date(var a):
                a.removeSubrange(range)
                table.columns[c].values = .date(a)
            case .text(var a):
                a.removeSubrange(range)
                table.columns[c].values = .text(a)
            }
            table.columns[c].revision += 1
        }
        table.rowCount -= range.count
        tables[id] = table
    }

    public mutating func setRowCount(table id: UUID, rows: Int) throws {
        var table = try tableOrThrow(id)
        guard rows >= 0 else { throw EditError("The row count cannot be negative.") }
        while table.rowCount > rows {
            try removeRows(table: id, rows: (table.rowCount - 1)..<table.rowCount)
            table = try tableOrThrow(id)
        }
        if rows > table.rowCount { grow(&table, to: rows) }
        tables[id] = table
    }

    @discardableResult
    public mutating func addColumn(table id: UUID, name: String? = nil) throws -> UUID {
        var table = try tableOrThrow(id)
        let column = Column(
            id: UUID(),
            name: newColumnName(in: table, requested: name),
            values: .number([Double](repeating: .nan, count: table.rowCount)))
        table.columns.append(column)
        tables[id] = table
        return column.id
    }

    @discardableResult
    public mutating func insertColumn(table id: UUID, at index: Int, name: String? = nil) throws -> UUID {
        var table = try tableOrThrow(id)
        guard index >= 0, index <= table.columns.count else {
            throw EditError("The column cannot be inserted there.")
        }
        let column = Column(
            id: UUID(),
            name: newColumnName(in: table, requested: name),
            values: .number([Double](repeating: .nan, count: table.rowCount)))
        table.columns.insert(column, at: index)
        tables[id] = table
        return column.id
    }

    private func newColumnName(in table: Table, requested: String?) -> String {
        let existing = Set(table.columns.map(\.name))
        if let requested { return Naming.unique(requested, existing: existing) }
        return Naming.availableColumnName(startingAt: table.columns.count, existing: existing)
    }

    public mutating func removeColumns(table id: UUID, columns indexes: [Int]) throws {
        var table = try tableOrThrow(id)
        for index in indexes { try checkColumn(table, index) }
        let removed = Set(indexes.map { table.columns[$0].id })
        for index in indexes.sorted(by: >) { table.columns.remove(at: index) }
        for index in table.columns.indices {
            if let target = table.columns[index].errorTarget, removed.contains(target) {
                table.columns[index].errorTarget = nil
            }
        }
        tables[id] = table
    }

    public mutating func moveColumn(table id: UUID, from: Int, to: Int) throws {
        var table = try tableOrThrow(id)
        try checkColumn(table, from)
        guard to >= 0, to < table.columns.count else {
            throw EditError("The column cannot be moved there.")
        }
        table.columns.insert(table.columns.remove(at: from), at: to)
        tables[id] = table
    }
}

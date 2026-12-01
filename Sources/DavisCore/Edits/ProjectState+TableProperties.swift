import DavisNumerics
import Foundation

extension ProjectState {
    public mutating func setTableShowsComments(table id: UUID, show: Bool) throws {
        var table = try tableOrThrow(id)
        table.showComments = show
        tables[id] = table
    }

    public mutating func editColumn<T>(
        table id: UUID, column: Int,
        keyPath: WritableKeyPath<Column, T>, value: T
    ) throws {
        var table = try tableOrThrow(id)
        try checkColumn(table, column)
        table.columns[column][keyPath: keyPath] = value
        tables[id] = table
    }

    public mutating func setColumnName(table id: UUID, column: Int, name: String) throws {
        var table = try tableOrThrow(id)
        try checkColumn(table, column)
        let others = Set(
            table.columns.enumerated()
                .filter { $0.offset != column }.map { $0.element.name })
        let cleaned = Naming.cleaned(name)
        let candidate = cleaned.isEmpty ? "Untitled" : cleaned
        guard !others.contains(candidate) else {
            throw EditError("A column named ‘\(candidate)’ already exists in this table.")
        }
        table.columns[column].name = candidate
        tables[id] = table
    }

    public mutating func setColumnComment(table id: UUID, column: Int, comment: String) throws {
        try editColumn(table: id, column: column, keyPath: \.comment, value: comment)
    }

    public mutating func setColumnRole(table id: UUID, column: Int, role: ColumnRole) throws {
        var table = try tableOrThrow(id)
        try checkColumn(table, column)
        let old = table
        let affectedID = table.columns[column].id
        if table.columns[column].role != role {
            table.columns[column].role = role
            table.columns[column].errorTarget = nil
            for index in table.columns.indices where table.columns[index].errorTarget == affectedID {
                if table.columns[index].role.errorTargetRole != role {
                    table.columns[index].errorTarget = nil
                }
            }
        }
        tables[id] = table
        syncSeriesToRoles(table: id, before: old)
    }

    public mutating func setColumnErrorTarget(table id: UUID, column: Int, target: UUID?) throws {
        var table = try tableOrThrow(id)
        try checkColumn(table, column)
        if let target {
            guard let role = table.columns[column].role.errorTargetRole,
                table.columns.contains(where: { $0.id == target && $0.role == role })
            else { throw EditError("Link the error column to a column with the matching axis role.") }
        }
        let old = table
        table.columns[column].errorTarget = target
        tables[id] = table
        syncSeriesToRoles(table: id, before: old)
    }

    public mutating func setColumnFormat(table id: UUID, column: Int, format: ColumnFormat) throws {
        try editColumn(table: id, column: column, keyPath: \.format, value: format)
    }

    public mutating func setColumnWidth(table id: UUID, column: Int, width: Double) throws {
        guard width > 0 else { throw EditError("The column width must be positive.") }
        try editColumn(table: id, column: column, keyPath: \.width, value: width)
    }

    public mutating func setColumnType(table id: UUID, column: Int, type: String) throws {
        var table = try tableOrThrow(id)
        try checkColumn(table, column)
        let rows = table.rowCount
        func nums(_ input: ColumnValues) -> [Double] {
            switch input {
            case .number(let a), .date(let a): return a
            case .text(let a): return a.map { Double($0) ?? .nan }
            }
        }
        func texts(_ input: ColumnValues) -> [String] {
            switch input {
            case .number(let a), .date(let a): return a.map { $0.isNaN ? "" : String($0) }
            case .text(let a): return a
            }
        }
        switch type {
        case "number":
            table.columns[column].values = .number(nums(table.columns[column].values))
        case "date":
            table.columns[column].values = .date(nums(table.columns[column].values))
        case "text":
            table.columns[column].values = .text(texts(table.columns[column].values))
        default:
            throw EditError("Unknown column type.")
        }
        table.columns[column].values = Self.resized(table.columns[column].values, count: rows)
        table.columns[column].revision += 1
        tables[id] = table
    }

    public mutating func mask(table id: UUID, column: Int, rows: Range<Int>) throws {
        var t = try tableOrThrow(id)
        try checkColumn(t, column)
        if let last = rows.last {
            try checkRow(t, rows.lowerBound)
            try checkRow(t, last)
        }
        Self.addMasks(rows.isEmpty ? IndexSet() : IndexSet(integersIn: rows), to: &t.columns[column])
        tables[id] = t
    }

    static func addMasks(_ rows: IndexSet, to column: inout Column) {
        if !rows.isEmpty {
            let existing = column.masked.ranges.reduce(into: IndexSet()) { $0.insert(integersIn: $1) }
            column.masked.ranges.append(contentsOf: rows.subtracting(existing).map { $0..<($0 + 1) })
            column.masked.ranges.sort { $0.lowerBound < $1.lowerBound }
        }
        column.revision += 1
    }

    public mutating func unmask(table id: UUID, column: Int, rows: Range<Int>) throws {
        var t = try tableOrThrow(id)
        try checkColumn(t, column)
        for r in rows { t.columns[column].masked.remove(r) }
        t.columns[column].revision += 1
        tables[id] = t
    }

    public mutating func clearMasks(table id: UUID, column: Int) throws {
        var t = try tableOrThrow(id)
        try checkColumn(t, column)
        t.columns[column].masked = RowSet()
        t.columns[column].revision += 1
        tables[id] = t
    }

    public enum FillKind {
        case rowNumbers
        case random(seed: UInt64)
    }

    public mutating func sort(
        table id: UUID, columns indexes: [Int], by key: Int,
        ascending: Bool, together: Bool
    ) throws {
        var t = try tableOrThrow(id)
        try checkColumn(t, key)
        for i in indexes { try checkColumn(t, i) }
        func val(_ c: Int, _ r: Int) -> Double {
            switch t.columns[c].values {
            case .number(let a), .date(let a): return a[r]
            case .text(let a): return Double(a[r]) ?? .nan
            }
        }
        let order = (0..<t.rowCount).sorted {
            ascending ? val(key, $0) < val(key, $1) : val(key, $0) > val(key, $1)
        }
        func reorder(_ input: ColumnValues) -> ColumnValues {
            switch input {
            case .number(let a): return .number(order.map { a[$0] })
            case .date(let a): return .date(order.map { a[$0] })
            case .text(let a): return .text(order.map { a[$0] })
            }
        }
        for c in indexes {
            t.columns[c].values = reorder(t.columns[c].values)
            t.columns[c].revision += 1
        }
        tables[id] = t
    }

    public mutating func normalize(table id: UUID, columns indexes: [Int]) throws {
        var t = try tableOrThrow(id)
        for c in indexes {
            try checkColumn(t, c)
            guard case .number(var a) = t.columns[c].values else {
                throw EditError("Only numeric columns can be normalized.")
            }
            let m = a.map { Swift.abs($0) }.max() ?? 0
            if m == 0 { throw EditError("A column of zeros cannot be normalized.") }
            a = a.map { $0 / m }
            t.columns[c].values = .number(a)
            t.columns[c].revision += 1
        }
        tables[id] = t
    }

    public mutating func fill(table id: UUID, columns indexes: [Int], with kind: FillKind) throws {
        var t = try tableOrThrow(id)
        var rng = SplitMix64(seed: 0)
        if case .random(let seed) = kind { rng = SplitMix64(seed: seed) }
        for c in indexes {
            try checkColumn(t, c)
            var a = [Double](repeating: 0, count: t.rowCount)
            for r in 0..<t.rowCount {
                switch kind {
                case .rowNumbers: a[r] = Double(r + 1)
                case .random: a[r] = rng.uniform()
                }
            }
            t.columns[c].values = .number(a)
            t.columns[c].revision += 1
        }
        tables[id] = t
    }
}

import Foundation

public enum PreparationRule: Equatable {
    case missing
    case outsideRange(minimum: Double, maximum: Double)

    fileprivate func matches(_ values: ColumnValues, row: Int) -> Bool {
        switch (self, values) {
        case (.missing, .number(let values)), (.missing, .date(let values)):
            return values[row].isNaN
        case (.missing, .text(let values)):
            return values[row].isEmpty
        case (.outsideRange(let minimum, let maximum), .number(let values)):
            return values[row] < minimum || values[row] > maximum
        default:
            return false
        }
    }
}

public struct PreparationPreview: Equatable {
    public struct ColumnMatch: Equatable {
        public let column: UUID
        public let matches: IndexSet
        public let newMasks: IndexSet
    }

    public let table: UUID
    public let rows: IndexSet
    public let rule: PreparationRule
    public let columns: [ColumnMatch]

    public var matchingRows: IndexSet {
        columns.reduce(into: IndexSet()) { $0.formUnion($1.matches) }
    }

    public var affectedRows: IndexSet {
        columns.reduce(into: IndexSet()) { $0.formUnion($1.newMasks) }
    }

    public var newMaskCount: Int {
        columns.reduce(0) { $0 + $1.newMasks.count }
    }
}

extension ProjectState {
    public func previewPreparation(
        table id: UUID, columns: [UUID], rows: IndexSet, rule: PreparationRule
    ) throws -> PreparationPreview {
        let table = try tableOrThrow(id)
        guard let last = rows.last, last < table.rowCount, !columns.isEmpty else {
            throw EditError("Select cells to prepare.")
        }
        if case .outsideRange(let minimum, let maximum) = rule {
            guard minimum.isFinite, maximum.isFinite, minimum <= maximum else {
                throw EditError("Enter a finite minimum and maximum in order.")
            }
        }
        let unique = Set(columns)
        let matches = try table.columns.filter { unique.contains($0.id) }.map { column in
            if case .outsideRange = rule {
                guard case .number = column.values else {
                    throw EditError("Select only numeric columns to use a range.")
                }
            }
            let existing = column.masked.ranges.reduce(into: IndexSet()) { $0.insert(integersIn: $1) }
            let matching = IndexSet(rows.lazy.filter { row in
                row < column.values.count && rule.matches(column.values, row: row)
            })
            return PreparationPreview.ColumnMatch(
                column: column.id, matches: matching, newMasks: matching.subtracting(existing))
        }
        guard matches.count == unique.count else { throw EditError("A selected column no longer exists.") }
        return PreparationPreview(table: id, rows: rows, rule: rule, columns: matches)
    }

    public mutating func applyPreparation(_ preview: PreparationPreview) throws {
        let current = try previewPreparation(
            table: preview.table, columns: preview.columns.map(\.column),
            rows: preview.rows, rule: preview.rule)
        guard current == preview else { throw EditError("The data changed. Review the preview again.") }
        var table = try tableOrThrow(preview.table)
        let newMasks = Dictionary(uniqueKeysWithValues: current.columns.map { ($0.column, $0.newMasks) })
        for index in table.columns.indices {
            guard let rows = newMasks[table.columns[index].id], !rows.isEmpty else { continue }
            Self.addMasks(rows, to: &table.columns[index])
        }
        tables[preview.table] = table
    }
}

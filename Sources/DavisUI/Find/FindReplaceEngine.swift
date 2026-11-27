import DavisCore
import Foundation

/// A single matching cell in a `DavisCore.Table`.
public struct TableMatch: Equatable {
    public var row: Int
    public var column: Int

    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }
}

/// A single matching UTF-16 range in a note.
public struct NoteMatch: Equatable {
    public var range: NSRange

    public init(range: NSRange) {
        self.range = range
    }
}

/// Pure, testable Find & Replace logic for tables and notes.
public enum FindReplaceEngine {
    /// Editable string representation of a table cell for search & replace.
    public static func cellString(_ table: DavisCore.Table, row: Int, column: Int) -> String {
        guard column >= 0, column < table.columns.count else { return "" }
        let col = table.columns[column]
        switch col.values {
        case .number(let a):
            guard row >= 0, row < a.count else { return "" }
            return CellFormatter.editable(a[row], format: col.format)
        case .date(let a):
            guard row >= 0, row < a.count, !a[row].isNaN else { return "" }
            return CellFormatter.editable(a[row], format: col.format)
        case .text(let a):
            guard row >= 0, row < a.count else { return "" }
            return a[row]
        }
    }

    /// Finds every cell in `table` whose text contains `query`, scanning row by row.
    public static func findInTable(
        _ table: DavisCore.Table,
        query: String,
        matchCase: Bool = false
    ) -> [TableMatch] {
        guard !query.isEmpty else { return [] }
        let options: String.CompareOptions = matchCase ? [] : [.caseInsensitive]
        var matches: [TableMatch] = []
        for r in 0..<table.rowCount {
            for c in 0..<table.columns.count {
                let text = cellString(table, row: r, column: c)
                if text.range(of: query, options: options) != nil {
                    matches.append(TableMatch(row: r, column: c))
                }
            }
        }
        return matches
    }

    /// Replaces the first matching occurrence of `query` in `match`'s cell.
    /// Returns `true` if the cell was updated; returns `false` if calculated or invalid number.
    @discardableResult
    public static func replaceInTable(
        state: inout ProjectState,
        tableID: UUID,
        match: TableMatch,
        query: String,
        replacement: String,
        matchCase: Bool = false
    ) throws -> Bool {
        guard !query.isEmpty, let table = state.tables[tableID],
            match.column >= 0, match.column < table.columns.count,
            match.row >= 0, match.row < table.rowCount
        else { return false }
        guard case .user = table.columns[match.column].source else { return false }

        let current = cellString(table, row: match.row, column: match.column)
        let options: String.CompareOptions = matchCase ? [] : [.caseInsensitive]
        guard let range = current.range(of: query, options: options) else { return false }
        let updated = current.replacingCharacters(in: range, with: replacement)

        if case .number = table.columns[match.column].values {
            let trimmed = updated.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, Double(trimmed) == nil {
                return false
            }
        }
        try state.setCell(table: tableID, column: match.column, row: match.row, text: updated)
        return true
    }

    /// Replaces all occurrences of `query` across editable cells in `tableID`.
    /// Returns the number of cells modified.
    @discardableResult
    public static func replaceAllInTable(
        state: inout ProjectState,
        tableID: UUID,
        query: String,
        replacement: String,
        matchCase: Bool = false
    ) throws -> Int {
        guard !query.isEmpty, let table = state.tables[tableID] else { return 0 }
        let options: String.CompareOptions = matchCase ? [] : [.caseInsensitive]
        var replacedCount = 0

        for r in 0..<table.rowCount {
            for c in 0..<table.columns.count {
                guard case .user = table.columns[c].source else { continue }
                let current = cellString(table, row: r, column: c)
                guard current.range(of: query, options: options) != nil else { continue }
                let updated = current.replacingOccurrences(
                    of: query, with: replacement, options: options)
                if case .number = table.columns[c].values {
                    let trimmed = updated.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty, Double(trimmed) == nil {
                        continue
                    }
                }
                try state.setCell(table: tableID, column: c, row: r, text: updated)
                replacedCount += 1
            }
        }
        return replacedCount
    }

    /// Finds all non-overlapping UTF-16 ranges of `query` in `text`.
    public static func findInNote(
        _ text: String,
        query: String,
        matchCase: Bool = false
    ) -> [NoteMatch] {
        guard !query.isEmpty else { return [] }
        let ns = text as NSString
        let options: NSString.CompareOptions = matchCase ? [] : [.caseInsensitive]
        var matches: [NoteMatch] = []
        var searchStart = 0
        while searchStart < ns.length {
            let range = ns.range(
                of: query,
                options: options,
                range: NSRange(location: searchStart, length: ns.length - searchStart))
            if range.location == NSNotFound || range.length == 0 { break }
            matches.append(NoteMatch(range: range))
            searchStart = range.location + range.length
        }
        return matches
    }

    /// Replaces one UTF-16 `match` in `text`.
    public static func replaceInNote(
        _ text: String,
        match: NoteMatch,
        replacement: String
    ) -> String {
        let ns = text as NSString
        guard match.range.location != NSNotFound,
            match.range.location + match.range.length <= ns.length
        else { return text }
        return ns.replacingCharacters(in: match.range, with: replacement)
    }

    /// Replaces all occurrences of `query` in `text` and returns the updated text + count.
    public static func replaceAllInNote(
        _ text: String,
        query: String,
        replacement: String,
        matchCase: Bool = false
    ) -> (text: String, count: Int) {
        let matches = findInNote(text, query: query, matchCase: matchCase)
        guard !matches.isEmpty else { return (text, 0) }
        let mutable = NSMutableString(string: text)
        for match in matches.reversed() {
            mutable.replaceCharacters(in: match.range, with: replacement)
        }
        return (mutable as String, matches.count)
    }
}

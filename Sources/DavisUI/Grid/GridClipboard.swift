import Foundation

/// Selection ↔ tab-separated text (architecture §10). Cells containing a tab,
/// quote or line break are quoted per RFC 4180 (double quotes doubled).
public enum GridClipboard {
    /// Wraps `text` when it contains a character TSV cannot hold bare.
    public static func quote(_ text: String) -> String {
        guard
            text.contains("\t") || text.contains("\n") || text.contains("\"")
                || text.contains("\r")
        else { return text }
        return "\"\(text.replacingOccurrences(of: "\"", with: "\"\""))\""
    }

    /// Reads one TSV field at `start`; returns the unquoted text and the index
    /// just past the field.
    public static func field(_ text: [Character], from start: Int) -> (String, Int) {
        var i = start
        guard i < text.count else { return ("", i) }
        if text[i] == "\"" {
            i += 1
            var value = ""
            while i < text.count {
                if text[i] == "\"" {
                    if i + 1 < text.count, text[i + 1] == "\"" {
                        value += "\""
                        i += 2
                        continue
                    }
                    i += 1
                    return (value, i)
                }
                value += String(text[i])
                i += 1
            }
            return (value, i)
        }
        var value = ""
        while i < text.count, text[i] != "\t", text[i] != "\n", text[i] != "\r" {
            value += String(text[i])
            i += 1
        }
        return (value, i)
    }

    /// Parses TSV text (LF/CRLF/CR) into rows of fields.
    public static func parse(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            let (value, next) = field(chars, from: i)
            row.append(value)
            i = next
            if i < chars.count, chars[i] == "\t" {
                i += 1
                continue
            }
            if i < chars.count, chars[i] == "\r" {
                i += 1
                if i < chars.count, chars[i] == "\n" { i += 1 }
                rows.append(row)
                row = []
                continue
            }
            if i < chars.count, chars[i] == "\n" {
                i += 1
                rows.append(row)
                row = []
                continue
            }
            break
        }
        if !row.isEmpty { rows.append(row) }
        return rows
    }

    /// Serializes rows of cell text to TSV.
    public static func write(_ rows: [[String]]) -> String {
        rows.map { $0.map(quote).joined(separator: "\t") }.joined(separator: "\n")
    }

    /// Copies `selection` out of the grid: sorted columns × rows, one TSV row
    /// per row. `text(row,column)` supplies the display text.
    public static func copy(
        _ selection: GridSelection, rows: Int, columns: Int,
        text: (Int, Int) -> String
    ) -> String {
        let cols = selection.columnSet(limit: columns).sorted()
        let rws = selection.rowSet(limit: rows).sorted()
        guard !cols.isEmpty, !rws.isEmpty else { return "" }
        return write(rws.map { r in cols.map { c in text(r, c) } })
    }
}

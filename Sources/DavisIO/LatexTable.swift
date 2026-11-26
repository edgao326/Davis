import DavisCore
import Foundation

/// A LaTeX `tabular` of a table: header row, `\hline`, one line per row.
/// Text cells and column names escape `& % _ # $ { }`.
public enum LatexTable {
    static let replacements: [(String, String)] = [
        ("\\", "\\textbackslash{}"),
        ("&", "\\&"), ("%", "\\%"), ("_", "\\_"), ("#", "\\#"),
        ("$", "\\$"), ("{", "\\{"), ("}", "\\}"),
    ]

    public static func export(_ table: Table) -> String {
        var out =
            "\\begin{tabular}{"
            + table.columns.map { _ in "l" }.joined() + "}\n"
        out += table.columns.map { escape($0.name) }.joined(separator: " & ") + " \\\\\n"
        out += "\\hline\n"
        for row in 0..<table.rowCount {
            out +=
                table.columns
                .map { escape(TextExporter.cell($0, row, displayed: true)) }
                .joined(separator: " & ") + " \\\\\n"
        }
        return out + "\\end{tabular}\n"
    }

    static func escape(_ text: String) -> String {
        var out = text
        for (source, target) in replacements {
            out = out.replacingOccurrences(of: source, with: target)
        }
        return out
    }
}

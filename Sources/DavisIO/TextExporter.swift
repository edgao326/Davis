import DavisCore
import Foundation

/// CSV and TSV with a header row, RFC 4180 quoting when a field needs it,
/// numbers at shortest round-trip precision or as displayed per the column
/// format.
public enum TextExporter {
    public static func csv(_ table: Table, displayed: Bool = false) -> String {
        delimited(table, separator: ",", displayed: displayed)
    }

    public static func tsv(_ table: Table, displayed: Bool = false) -> String {
        delimited(table, separator: "\t", displayed: displayed)
    }

    static func delimited(
        _ table: Table, separator: Character,
        displayed: Bool
    ) -> String {
        var lines = [
            table.columns.map { quote($0.name, separator: separator) }
                .joined(separator: String(separator))
        ]
        for row in 0..<table.rowCount {
            lines.append(
                table.columns
                    .map { quote(cell($0, row, displayed: displayed), separator: separator) }
                    .joined(separator: String(separator)))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func cell(_ column: Column, _ row: Int, displayed: Bool) -> String {
        switch column.values {
        case .number(let a), .date(let a):
            guard row < a.count, !a[row].isNaN else { return "" }
            if displayed {
                return formatted(a[row], format: column.format)
            }
            return String(a[row])
        case .text(let a):
            return row < a.count ? a[row] : ""
        }
    }

    private static func formatted(_ value: Double, format: ColumnFormat) -> String {
        switch format {
        case .automatic(let significant):
            return String(format: "%.\(max(significant, 1))g", value)
        case .decimal(let places):
            return String(format: "%.\(max(places, 0))f", value)
        case .automaticDecimal(let places):
            return ColumnFormat.automaticDecimalText(value, places: places)
        case .scientific(let places):
            return String(format: "%.\(max(places, 0))e", value)
        case .significant(let digits):
            return String(format: "%.*g", min(15, max(1, digits)), value)
        case .date(let pattern):
            let formatter = DateFormatter()
            formatter.dateFormat = pattern
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            return formatter.string(from: Date(timeIntervalSince1970: value))
        case .month(let short):
            let names =
                short
                ? [
                    "Jan", "Feb", "Mar", "Apr", "May", "Jun",
                    "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
                ]
                : [
                    "January", "February", "March", "April", "May", "June",
                    "July", "August", "September", "October", "November", "December",
                ]
            return name(for: value, in: names)
        case .weekday(let short):
            let names =
                short
                ? ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
                : [
                    "Monday", "Tuesday", "Wednesday", "Thursday",
                    "Friday", "Saturday", "Sunday",
                ]
            return name(for: value, in: names)
        case .text:
            return String(value)
        }
    }

    private static func name(for value: Double, in names: [String]) -> String {
        guard let ordinal = Int(exactly: value.rounded(.towardZero)),
            ordinal > 0, ordinal <= names.count
        else { return String(value) }
        return names[ordinal - 1]
    }

    /// RFC 4180: quote when the field contains the separator, a quote or a
    /// line break; inner quotes double.
    private static func quote(_ field: String, separator: Character) -> String {
        guard
            field.contains(separator) || field.contains("\"")
                || field.contains("\n") || field.contains("\r")
        else {
            return field
        }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}

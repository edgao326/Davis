import DavisCore
import Foundation

/// Value + `ColumnFormat` → display string (architecture §10, part-2 M3).
/// Display uses the true minus sign U+2212; copy and edit use ASCII.
public enum CellFormatter {
    /// The display string for `value` under `format`.
    public static func display(_ value: Double, format: ColumnFormat) -> String {
        if case .automatic = format, !value.isFinite { return String(value) }
        guard !value.isNaN else { return "" }
        return minusSign(ascii(value, format: format))
    }

    /// The text for the editing field and the clipboard: ASCII minus.
    public static func editable(_ value: Double, format: ColumnFormat) -> String {
        if case .automatic = format, !value.isFinite { return String(value) }
        guard !value.isNaN else { return "" }
        return ascii(value, format: format)
    }

    private static func ascii(_ value: Double, format: ColumnFormat) -> String {
        switch format {
        case .automatic(let significant):
            return automatic(value, significant: significant)
        case .automaticDecimal(let places):
            return ColumnFormat.automaticDecimalText(value, places: places)
        case .decimal(let places):
            return String(format: "%.\(places)f", value)
        case .scientific(let places):
            return scientific(value, places: places, trim: false)
        case .significant(let digits):
            return String(format: "%.*g", min(15, max(1, digits)), value)
        case .text:
            return shortest(value)
        case .date(let pattern):
            let formatter = DateFormatter()
            formatter.dateFormat = pattern
            formatter.locale = Locale(identifier: "en_US_POSIX")
            return formatter.string(from: Date(timeIntervalSince1970: value))
        case .month(let short):
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = short ? "MMM" : "MMMM"
            return formatter.string(from: Date(timeIntervalSince1970: value))
        case .weekday(let short):
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = short ? "EEE" : "EEEE"
            return formatter.string(from: Date(timeIntervalSince1970: value))
        }
    }

    /// Up to `n` significant digits, trailing zeros removed; exponent form
    /// when the base-10 exponent is below −4 or at least `n`.
    public static func automatic(_ value: Double, significant n: Int) -> String {
        guard value.isFinite else { return String(value) }
        if value == 0 { return "0" }
        let n = min(324, max(1, n))
        guard let exp10 = Int(exactly: floor(log10(abs(value)))) else { return String(value) }
        if exp10 < -4 || exp10 >= n {
            return scientific(value, places: n - 1, trim: true)
        }
        let places = max(0, n - 1 - exp10)
        return trimmed(String(format: "%.\(places)f", value))
    }

    /// `places` decimals in scientific form; `trim` drops trailing zeros in
    /// the mantissa (automatic keeps them only when named "Scientific").
    public static func scientific(_ value: Double, places: Int, trim: Bool) -> String {
        guard !value.isNaN else { return "" }
        var body = String(format: "%.\(max(0, places))e", value)
        guard let eIndex = body.firstIndex(of: "e") else { return body }
        var mantissa = String(body[body.startIndex..<eIndex])
        if trim { mantissa = trimmed(mantissa) }
        // Normalise the exponent to sign + two digits ("e+06").
        let expText = String(body[body.index(after: eIndex)...])
        let expValue = Int(expText) ?? 0
        body = mantissa + "e" + (expValue < 0 ? "-" : "+")
        return body + String(format: "%02d", abs(expValue))
    }

    /// The shortest round-trip decimal.
    static func shortest(_ value: Double) -> String {
        guard !value.isNaN else { return "" }
        var text = "\(value)"
        if text.hasSuffix(".0") { text = String(text.dropLast(2)) }
        return text
    }

    /// Strips trailing zeros and a trailing decimal point.
    private static func trimmed(_ text: String) -> String {
        guard text.contains(".") else { return text }
        var t = text
        while t.hasSuffix("0") { t = String(t.dropLast()) }
        if t.hasSuffix(".") { t = String(t.dropLast()) }
        return t
    }

    private static func minusSign(_ text: String) -> String {
        text.replacingOccurrences(of: "-", with: "\u{2212}")
    }
}

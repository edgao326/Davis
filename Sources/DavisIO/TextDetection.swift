import DavisCore
import Foundation

extension TextImporter {
    /// Guesses encoding, skip lines, separator, decimal separator and header
    /// from the bytes (architecture §9.2).
    public static func detect(_ data: Data) -> TextImportOptions {
        var options = TextImportOptions()
        let text = decode(data, options: options)
        let allLines = splitLines(text)
        // Skip up to five junk lines: the first skip where some separator gives
        // a consistent multi-column count over the next 50 non-empty lines.
        for skip in 0..<6 {
            let lines = Array(allLines.dropFirst(skip).prefix(50))
                .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            guard !lines.isEmpty else { continue }
            for candidate in [Separator.tab, .comma, .semicolon, .space] {
                let counts = lines.map { fieldCount($0, separator: candidate) }
                if let first = counts.first, first > 1, counts.allSatisfy({ $0 == first }) {
                    options.skipLines = skip
                    options.separator = candidate
                    if candidate == .space { options.mergeRepeatedSeparators = true }
                    options.decimal = detectDecimal(lines: lines, separator: candidate)
                    options.firstRowIsHeader = detectHeader(lines: lines, options: options)
                    return options
                }
            }
        }
        // Single-column or free text: no separator wins.
        options.firstRowIsHeader = false
        return options
    }

    /// Lines split on LF, CRLF and lone CR. Iterates Unicode scalars because
    /// "\r\n" is a single `Character`.
    static func splitLines(_ text: String) -> [String] {
        var lines: [String] = []
        var current = String.UnicodeScalarView()
        var iterator = text.unicodeScalars.makeIterator()
        var pendingCR = false
        while let scalar = iterator.next() {
            if pendingCR {
                pendingCR = false
                if scalar == "\n" { continue }
            }
            if scalar == "\r" {
                lines.append(String(current))
                current = String.UnicodeScalarView()
                pendingCR = true
                continue
            }
            if scalar == "\n" {
                lines.append(String(current))
                current = String.UnicodeScalarView()
                continue
            }
            current.append(scalar)
        }
        lines.append(String(current))
        return lines
    }

    /// Field count for one line, quote-aware. Space counts non-empty runs.
    static func fieldCount(_ line: String, separator: Separator) -> Int {
        let sep = separatorCharacters(separator)
        if separator == .space {
            return line.split { sep.contains($0) }.count
        }
        var count = 1
        var inQuotes = false
        for ch in line {
            if ch == "\"" { inQuotes.toggle() }
            if !inQuotes && sep.contains(ch) { count += 1 }
        }
        return count
    }

    static func separatorCharacters(_ separator: Separator) -> Set<Character> {
        switch separator {
        case .tab: return ["\t"]
        case .comma: return [","]
        case .semicolon: return [";"]
        case .space: return [" "]
        case .custom(let s): return Set(s)
        case .automatic: return []
        }
    }

    /// A semicolon-separated file whose fields look like `12,5` uses decimal
    /// commas.
    private static func detectDecimal(lines: [String], separator: Separator) -> DecimalSeparator {
        guard separator == .semicolon else { return .period }
        let pattern = #"^-?\d+,\d+$"#
        for line in lines.prefix(10) {
            for field in splitFields(
                line, separator: separator, merge: false,
                trim: true)
            {
                if field.range(of: pattern, options: .regularExpression) != nil {
                    return .comma
                }
            }
        }
        return .period
    }

    /// "Has header" when the first row contains no number and the second
    /// contains at least one.
    private static func detectHeader(lines: [String], options: TextImportOptions) -> Bool {
        guard lines.count >= 2 else { return false }
        let sep = options.separator
        let merge = options.mergeRepeatedSeparators
        let first = splitFields(lines[0], separator: sep, merge: merge, trim: true)
        let second = splitFields(lines[1], separator: sep, merge: merge, trim: true)
        func isNumber(_ s: String) -> Bool {
            var t = s
            if options.decimal == .comma { t = t.replacingOccurrences(of: ",", with: ".") }
            return Double(t) != nil
        }
        return first.allSatisfy { !isNumber($0) } && second.contains(where: isNumber)
    }

    /// Quote-aware field splitting (RFC 4180): quotes may wrap fields, `""` is
    /// an escaped quote, quoted fields may contain separators. `merge`
    /// collapses runs of separator characters.
    static func splitFields(
        _ line: String, separator: Separator, merge: Bool,
        trim: Bool
    ) -> [String] {
        let sep = separatorCharacters(separator)
        let chars = Array(line)
        var fields: [String] = []
        var field = ""
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if ch == "\"", field.trimmingCharacters(in: .whitespaces).isEmpty {
                i += 1
                while i < chars.count {
                    if chars[i] == "\"" {
                        if i + 1 < chars.count && chars[i + 1] == "\"" {
                            field.append("\"")
                            i += 2
                            continue
                        }
                        i += 1
                        break
                    }
                    field.append(chars[i])
                    i += 1
                }
                // Ignore anything between the closing quote and the separator.
                while i < chars.count && !sep.contains(chars[i]) { i += 1 }
            } else if sep.contains(ch) {
                fields.append(field)
                field = ""
                if merge {
                    while i < chars.count && sep.contains(chars[i]) { i += 1 }
                    continue
                }
                i += 1
            } else {
                field.append(ch)
                i += 1
            }
        }
        fields.append(field)
        if trim {
            fields = fields.map { $0.trimmingCharacters(in: .whitespaces) }
        }
        return fields
    }
}

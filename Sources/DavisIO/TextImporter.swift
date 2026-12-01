import DavisCore
import Foundation

public enum Separator: Codable, Equatable {
    case automatic, tab, comma, semicolon, space
    case custom(String)
}

public enum DecimalSeparator: String, Codable, Equatable {
    case period, comma
}

public enum TextEncoding: String, Codable, Equatable {
    case automatic, utf8, utf16, latin1
}

public struct TextImportOptions: Equatable {
    public var separator = Separator.automatic
    public var skipLines = 0
    public var firstRowIsHeader = true
    public var decimal = DecimalSeparator.period
    public var mergeRepeatedSeparators = false
    public var trimWhitespace = true
    public var missingTokens = ["NA", "NaN", "-"]
    public var encoding = TextEncoding.automatic

    public init() {}
}

public enum ImportedColumnKind: String, CaseIterable, Codable, Equatable {
    case number, text, date
}

public struct RawImportedTable: Equatable {
    public var headers: [String]
    public var rows: [[String]]
    public var totalRowCount: Int
    public var columnCount: Int
    public var hasHeader: Bool

    public var columnNames: [String] {
        var named = Set<String>()
        let reserved = Set(headers.map(Naming.cleaned).filter { !$0.isEmpty })
        return (0..<columnCount).map { index in
            let header = index < headers.count ? Naming.cleaned(headers[index]) : ""
            let name: String
            if header.isEmpty {
                name = Naming.availableColumnName(startingAt: index, existing: reserved.union(named))
            } else if named.contains(header) {
                name = Naming.unique(header, existing: reserved.union(named))
            } else {
                name = header
            }
            named.insert(name)
            return name
        }
    }
}

public struct ParsedImportedColumn {
    public var column: Column
    public var kind: ImportedColumnKind
    public var unreadableRows: Set<Int>
    public var missingRows: Set<Int>
}

/// One imported column plus the count of fields that did not parse.
public struct ImportedColumn {
    public var column: Column
    public var unreadable: Int

    public init(column: Column, unreadable: Int) {
        self.column = column
        self.unreadable = unreadable
    }
}

public struct ImportedTable {
    public var name: String
    public var columns: [ImportedColumn]
    public var rowCount: Int
    /// True when a header row supplied the column names.
    public var hasHeader: Bool

    public init(name: String, columns: [ImportedColumn], rowCount: Int, hasHeader: Bool) {
        self.name = name
        self.columns = columns
        self.rowCount = rowCount
        self.hasHeader = hasHeader
    }
}

public enum TextImporter {
    /// Decodes bytes per the encoding option; automatic sniffs a BOM then tries
    /// UTF-8, then falls back to Latin-1 (which never fails).
    static func decode(_ data: Data, options: TextImportOptions) -> String {
        switch options.encoding {
        case .utf8:
            return String(decoding: data, as: UTF8.self)
        case .utf16:
            return utf16(data)
        case .latin1:
            return latin1(data)
        case .automatic:
            if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
                return utf16(data)
            }
            if let utf8 = String(data: data, encoding: .utf8) {
                return utf8
            }
            return latin1(data)
        }
    }

    /// UTF-16 with BOM sniffing (FF FE = little-endian, FE FF = big-endian).
    static func utf16(_ data: Data) -> String {
        var bytes = data[...]
        var littleEndian = true
        if data.starts(with: [0xFF, 0xFE]) {
            bytes = data.dropFirst(2)
        } else if data.starts(with: [0xFE, 0xFF]) {
            bytes = data.dropFirst(2)
            littleEndian = false
        }
        var units: [UInt16] = []
        var index = bytes.startIndex
        while index + 1 < bytes.endIndex {
            let unit =
                littleEndian
                ? UInt16(bytes[index]) | UInt16(bytes[index + 1]) << 8
                : UInt16(bytes[index]) << 8 | UInt16(bytes[index + 1])
            units.append(unit)
            index += 2
        }
        return String(decoding: units, as: UTF16.self)
    }

    /// Latin-1 (ISO 8859-1): every byte is a code point.
    static func latin1(_ data: Data) -> String {
        var scalars = String.UnicodeScalarView()
        for byte in data {
            if let scalar = Unicode.Scalar(UInt32(byte)) {
                scalars.append(scalar)
            }
        }
        return String(scalars)
    }
}

extension TextImporter {
    /// Splits `data` into raw header and data rows (up to `maxRows` if given),
    /// recording the total row count in the file.
    public static func readRaw(
        _ data: Data, options: TextImportOptions,
        maxRows: Int? = nil
    ) throws -> RawImportedTable {
        var text = decode(data, options: options)
        if options.skipLines > 0 {
            text = splitLines(text).dropFirst(options.skipLines).joined(separator: "\n")
        }
        let lines = records(text, separator: options.separator)
        guard !lines.isEmpty else { throw EditError("The file contains no data.") }
        var rows = lines.map {
            splitFields(
                $0, separator: options.separator,
                merge: options.mergeRepeatedSeparators,
                trim: options.trimWhitespace)
        }
        var names: [String] = []
        if options.firstRowIsHeader, let header = rows.first {
            names = header
            rows = Array(rows.dropFirst())
        }
        let totalRowCount = rows.count
        let columnCount = max(rows.map { $0.count }.max() ?? 0, names.count)
        if let maxRows { rows = Array(rows.prefix(max(0, maxRows))) }
        guard columnCount > 0 else { throw EditError("The file contains no data.") }
        return RawImportedTable(
            headers: names, rows: rows, totalRowCount: totalRowCount,
            columnCount: columnCount,
            hasHeader: options.firstRowIsHeader && !names.isEmpty)
    }

    /// Parses one raw column, optionally overriding the inferred type or role.
    public static func parseColumn(
        index: Int, fields: [String], name: String,
        options: TextImportOptions, columnCount: Int,
        typeOverride: ImportedColumnKind? = nil,
        roleOverride: ColumnRole? = nil
    ) -> ParsedImportedColumn {
        let missing = Set(options.missingTokens)
        func missingOrEmpty(_ s: String) -> Bool { s.isEmpty || missing.contains(s) }
        func number(_ s: String) -> Double? {
            var t = s
            if options.decimal == .comma { t = t.replacingOccurrences(of: ",", with: ".") }
            guard let value = Double(t), value.isFinite else { return nil }
            return value
        }
        let kind: ImportedColumnKind
        if let typeOverride {
            kind = typeOverride
        } else {
            let present = fields.filter { !missingOrEmpty($0) }
            let numericCount = present.filter { number($0) != nil }.count
            let isDate = !present.isEmpty && present.allSatisfy { parseDate($0) != nil }
            let isNumber =
                !present.isEmpty
                && Double(numericCount) / Double(present.count) >= 0.9
            if isDate {
                kind = .date
            } else if isNumber {
                kind = .number
            } else {
                kind = .text
            }
        }
        let cleanName = Naming.cleaned(name)
        let columnName = cleanName.isEmpty ? Naming.columnName(at: index) : cleanName
        let role: ColumnRole = roleOverride ?? (columnCount > 1 && index == 0 ? .x : .y)
        var unreadableRows: Set<Int> = []
        let missingRows = Set(fields.indices.filter { missingOrEmpty(fields[$0]) })
        switch kind {
        case .date:
            var values: [Double] = []
            values.reserveCapacity(fields.count)
            for (row, s) in fields.enumerated() {
                if missingOrEmpty(s) {
                    values.append(.nan)
                } else if let v = parseDate(s) {
                    values.append(v)
                } else {
                    unreadableRows.insert(row)
                    values.append(.nan)
                }
            }
            let column = Column(
                id: UUID(), name: columnName, role: role,
                values: .date(values), format: .date(pattern: "yyyy-MM-dd HH:mm:ss"))
            return ParsedImportedColumn(
                column: column, kind: .date, unreadableRows: unreadableRows, missingRows: missingRows)
        case .number:
            var values: [Double] = []
            values.reserveCapacity(fields.count)
            for (row, s) in fields.enumerated() {
                if missingOrEmpty(s) {
                    values.append(.nan)
                } else if let v = number(s) {
                    values.append(v)
                } else {
                    unreadableRows.insert(row)
                    values.append(.nan)
                }
            }
            let column = Column(
                id: UUID(), name: columnName, role: role,
                values: .number(values))
            return ParsedImportedColumn(
                column: column, kind: .number, unreadableRows: unreadableRows, missingRows: missingRows)
        case .text:
            let values = fields.map { missingOrEmpty($0) ? "" : $0 }
            let column = Column(
                id: UUID(), name: columnName, role: role,
                values: .text(values), format: .text)
            return ParsedImportedColumn(
                column: column, kind: .text, unreadableRows: [], missingRows: missingRows)
        }
    }

    /// Reads bytes into an `ImportedTable` following the options and the rules
    /// of architecture §9.2.
    public static func read(
        _ data: Data, options: TextImportOptions,
        maxRows: Int? = nil
    ) throws -> ImportedTable {
        let raw = try readRaw(data, options: options, maxRows: maxRows)
        let names = raw.columnNames
        var imported: [ImportedColumn] = []
        for c in 0..<raw.columnCount {
            let fields = raw.rows.map { c < $0.count ? $0[c] : "" }
            let parsed = parseColumn(
                index: c, fields: fields,
                name: names[c],
                options: options, columnCount: raw.columnCount)
            imported.append(
                ImportedColumn(column: parsed.column, unreadable: parsed.unreadableRows.count))
        }
        return ImportedTable(
            name: "Import", columns: imported, rowCount: raw.rows.count,
            hasHeader: raw.hasHeader)
    }

    /// `yyyy-MM-dd`, `yyyy-MM-dd HH:mm[:ss]` and `yyyy/MM/dd` → epoch seconds UTC.
    static func parseDate(_ s: String) -> Double? {
        let pattern = #"^(\d{4})[-/](\d{2})[-/](\d{2})(?:[ T](\d{2}):(\d{2})(?::(\d{2}))?)?$"#
        guard let match = s.range(of: pattern, options: .regularExpression),
            match == s.startIndex..<s.endIndex
        else { return nil }
        let parts = s.split { $0 == "-" || $0 == "/" || $0 == " " || $0 == "T" || $0 == ":" }
        guard parts.count >= 3, let year = Int(parts[0]), let month = Int(parts[1]),
            let day = Int(parts[2])
        else { return nil }
        var components = DateComponents()
        components.calendar = Calendar(identifier: .gregorian)
        components.timeZone = TimeZone(secondsFromGMT: 0)
        components.year = year
        components.month = month
        components.day = day
        if parts.count >= 5 {
            components.hour = Int(parts[3])
            components.minute = Int(parts[4])
            components.second = parts.count >= 6 ? Int(parts[5]) : 0
        }
        guard let date = components.date else { return nil }
        return date.timeIntervalSince1970
    }
}

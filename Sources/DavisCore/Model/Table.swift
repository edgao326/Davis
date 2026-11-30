import Foundation

public struct Table: Codable, Equatable {
    public var id: UUID
    public var name: String
    public var label = ""
    public var columns: [Column]
    public var rowCount: Int
    public var showComments = false
    public var created: Date

    public init(
        id: UUID, name: String, columns: [Column], rowCount: Int,
        created: Date = Date(timeIntervalSince1970: 0)
    ) {
        self.id = id
        self.name = name
        self.columns = columns
        self.rowCount = rowCount
        self.created = created
    }
}

public struct Column: Equatable {
    public var id: UUID
    public var name: String
    public var comment = ""
    public var unit = ""
    public var longName = ""
    public var role: ColumnRole
    public var errorTarget: UUID?
    public var values: ColumnValues
    public var format: ColumnFormat
    public var width: Double = 96
    public var masked = RowSet()
    public var source: ColumnSource = .user
    public var revision: UInt64 = 0

    public var axisTitle: String {
        let title = longName.isEmpty ? name : longName
        return unit.isEmpty ? title : "\(title) (\(unit))"
    }

    public init(
        id: UUID, name: String, role: ColumnRole = .y, values: ColumnValues,
        format: ColumnFormat = .automaticDecimal(places: 6)
    ) {
        self.id = id
        self.name = name
        self.role = role
        self.values = values
        self.format = format
    }
}

public enum ColumnRole: String, Codable, Equatable {
    case x, y, z, xError, yError, label, none

    public var errorTargetRole: ColumnRole? {
        switch self {
        case .xError: return .x
        case .yError: return .y
        default: return nil
        }
    }
}

public enum ColumnValues: Equatable {
    case number([Double])
    case text([String])
    case date([Double])

    public static func == (a: ColumnValues, b: ColumnValues) -> Bool {
        switch (a, b) {
        case (.number(let x), .number(let y)), (.date(let x), .date(let y)):
            return x.count == y.count && zip(x, y).allSatisfy { $0 == $1 || ($0.isNaN && $1.isNaN) }
        case (.text(let x), .text(let y)):
            return x == y
        default:
            return false
        }
    }

    public var count: Int {
        switch self {
        case .number(let a), .date(let a): return a.count
        case .text(let a): return a.count
        }
    }

    public func hasEntries(from row: Int = 0) -> Bool {
        switch self {
        case .number(let values), .date(let values):
            return values.dropFirst(row).contains { !$0.isNaN }
        case .text(let values):
            return values.dropFirst(row).contains { !$0.isEmpty }
        }
    }

    public static func empty(kind: ColumnKind, count: Int) -> ColumnValues {
        switch kind {
        case .number: return .number([Double](repeating: .nan, count: count))
        case .date: return .date([Double](repeating: .nan, count: count))
        case .text: return .text([String](repeating: "", count: count))
        }
    }
}

public enum ColumnKind: String, Codable, Equatable {
    case number, text, date
}

extension Column: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, name, comment, unit, longName, role, errorTarget, values, format, width, masked, source, revision
    }

    /// A `{"kind","file","count"}` data-file reference for the `values` field.
    private struct ValuesRef: Encodable {
        var kind: String
        var file: String
        var count: Int
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(comment, forKey: .comment)
        if !unit.isEmpty { try c.encode(unit, forKey: .unit) }
        if !longName.isEmpty { try c.encode(longName, forKey: .longName) }
        try c.encode(role, forKey: .role)
        try c.encodeIfPresent(errorTarget, forKey: .errorTarget)
        if let key = DavisCodecContext.filesKey,
            let box = encoder.userInfo[key] as? CodecDataFiles
        {
            try c.encode(valuesReference(box: box), forKey: .values)
        } else {
            try c.encode(values, forKey: .values)
        }
        try c.encode(format, forKey: .format)
        try c.encode(width, forKey: .width)
        try c.encode(masked, forKey: .masked)
        try c.encode(source, forKey: .source)
        try c.encode(revision, forKey: .revision)
    }

    private func valuesReference(box: CodecDataFiles) -> ValuesRef {
        switch values {
        case .number(let values):
            let file = "data/\(id.uuidString).f64"
            box.files[file] = CodecDataFiles.doublesData(values)
            return ValuesRef(kind: "number", file: file, count: values.count)
        case .date(let values):
            let file = "data/\(id.uuidString).f64"
            box.files[file] = CodecDataFiles.doublesData(values)
            return ValuesRef(kind: "date", file: file, count: values.count)
        case .text(let values):
            let file = "data/\(id.uuidString).json"
            box.files[file] = (try? JSONSerialization.data(withJSONObject: values)) ?? Data()
            return ValuesRef(kind: "text", file: file, count: values.count)
        }
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        comment = try c.decodeIfPresent(String.self, forKey: .comment) ?? ""
        unit = try c.decodeIfPresent(String.self, forKey: .unit) ?? ""
        longName = try c.decodeIfPresent(String.self, forKey: .longName) ?? ""
        role = try c.decodeIfPresent(ColumnRole.self, forKey: .role) ?? .y
        errorTarget = try c.decodeIfPresent(UUID.self, forKey: .errorTarget)
        format =
            try c.decodeIfPresent(ColumnFormat.self, forKey: .format)
            ?? .automatic(significant: 6)
        width = try c.decodeIfPresent(Double.self, forKey: .width) ?? 96
        masked = try c.decodeIfPresent(RowSet.self, forKey: .masked) ?? RowSet()
        source = try c.decodeIfPresent(ColumnSource.self, forKey: .source) ?? .user
        revision = try c.decodeIfPresent(UInt64.self, forKey: .revision) ?? 0

        let envelope = try c.decode(ValuesEnvelopeDecodable.self, forKey: .values).envelope
        if let file = envelope.file {
            guard (0...10_000_000).contains(envelope.count) else {
                throw DecodingError.dataCorruptedError(forKey: .values, in: c, debugDescription: "Invalid column length.")
            }
            values = Column.decodeValuesFile(
                file, kind: envelope.kind, count: envelope.count, decoder: decoder)
        } else if envelope.kind == "text", let strings = envelope.strings {
            values = .text(strings)
        } else if envelope.kind == "date" {
            values = .date((envelope.numbers ?? []).map { $0 ?? .nan })
        } else {
            values = .number((envelope.numbers ?? []).map { $0 ?? .nan })
        }
    }

    private static func decodeValuesFile(
        _ file: String, kind: String, count: Int,
        decoder: Decoder
    ) -> ColumnValues {
        var data: Data?
        if let key = DavisCodecContext.filesKey,
            let box = decoder.userInfo[key] as? CodecDataFiles
        {
            if let found = box.files[file] {
                data = found
            } else {
                box.warnings.append(
                    "The data file \(file) is missing; the column was left empty.")
            }
        }
        switch kind {
        case "text":
            var strings = [String](repeating: "", count: count)
            if let data,
                let array = try? JSONSerialization.jsonObject(with: data) as? [String]
            {
                strings = (0..<count).map { $0 < array.count ? array[$0] : "" }
            }
            return .text(strings)
        case "date":
            let doubles = data.flatMap { CodecDataFiles.doubles($0, count: count) }
            return .date(doubles ?? [Double](repeating: .nan, count: count))
        default:
            let doubles = data.flatMap { CodecDataFiles.doubles($0, count: count) }
            return .number(doubles ?? [Double](repeating: .nan, count: count))
        }
    }
}

private struct ValuesEnvelopeDecodable: Decodable {
    var envelope:
        (
            kind: String, file: String?, count: Int,
            numbers: [Double?]?, strings: [String]?
        )

    private enum Keys: String, CodingKey { case kind, values, file, count }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        let kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "number"
        let file = try c.decodeIfPresent(String.self, forKey: .file)
        let count = try c.decodeIfPresent(Int.self, forKey: .count) ?? 0
        var numbers: [Double?]?
        var strings: [String]?
        if let n = try? c.decode([Double?].self, forKey: .values) {
            numbers = n
        } else {
            strings = try? c.decode([String].self, forKey: .values)
        }
        envelope = (kind, file, count, numbers, strings)
    }
}

extension ColumnValues: Codable {
    private enum CodingKeys: String, CodingKey { case kind, values }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .number(let values):
            try container.encode("number", forKey: .kind)
            try container.encode(values.map { $0.isNaN ? nil : $0 }, forKey: .values)
        case .date(let values):
            try container.encode("date", forKey: .kind)
            try container.encode(values.map { $0.isNaN ? nil : $0 }, forKey: .values)
        case .text(let values):
            try container.encode("text", forKey: .kind)
            try container.encode(values, forKey: .values)
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try container.decode(String.self, forKey: .kind)
        switch kind {
        case "number":
            self = .number(try container.decode([Double?].self, forKey: .values).map { $0 ?? .nan })
        case "date":
            self = .date(try container.decode([Double?].self, forKey: .values).map { $0 ?? .nan })
        default:
            self = .text(try container.decode([String].self, forKey: .values))
        }
    }
}

public enum ColumnFormat: Codable, Equatable {
    case automatic(significant: Int)
    case automaticDecimal(places: Int)
    case decimal(places: Int)
    case scientific(places: Int)
    case significant(digits: Int)
    case text
    case date(pattern: String)
    case month(short: Bool)
    case weekday(short: Bool)
}

extension ColumnFormat {
    public static func automaticDecimalText(_ value: Double, places: Int) -> String {
        let text = String(format: "%.*f", min(15, max(0, places)), value)
        guard text.contains(".") else { return text }
        let trimmed = String(text.reversed().drop(while: { $0 == "0" }).reversed())
        return trimmed.hasSuffix(".") ? String(trimmed.dropLast()) : trimmed
    }
}

public struct RowSet: Codable, Equatable {
    public var ranges: [Range<Int>] = []

    public init() {}
    public init(ranges: [Range<Int>]) {
        self.ranges = ranges
    }

    public func contains(_ row: Int) -> Bool {
        ranges.contains { $0.contains(row) }
    }

    public mutating func insert(_ row: Int) {
        guard !contains(row) else { return }
        ranges.append(row..<(row + 1))
        ranges.sort { $0.lowerBound < $1.lowerBound }
    }

    public mutating func remove(_ row: Int) {
        ranges = ranges.filter { !$0.contains(row) }
    }
}

public enum ColumnSource: Codable, Equatable {
    case user
    case derived(UUID)
}

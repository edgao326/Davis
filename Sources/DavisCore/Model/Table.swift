import Foundation

public struct Table: Codable, Equatable {
    public var id: UUID
    public var name: String
    public var label = ""
    public var columns: [Column]
    public var rowCount: Int
    public var showComments = false
    public var created: Date
    public init(id: UUID, name: String, columns: [Column], rowCount: Int, created: Date = Date(timeIntervalSince1970: 0)) {
        self.id = id; self.name = name; self.columns = columns; self.rowCount = rowCount; self.created = created
    }
}

public struct Column: Codable, Equatable {
    public var id: UUID
    public var name: String
    public var comment = ""
    public var role: ColumnRole
    public var values: ColumnValues
    public var format: ColumnFormat
    public var width: Double = 96
    public var masked = RowSet()
    public var source: ColumnSource = .user
    public var revision: UInt64 = 0
    public init(id: UUID, name: String, role: ColumnRole = .y, values: ColumnValues, format: ColumnFormat = .automatic(significant: 6)) {
        self.id = id; self.name = name; self.role = role; self.values = values; self.format = format
    }
}

public enum ColumnRole: String, Codable, Equatable { case x, y, z, xError, yError, label, none }
public enum ColumnValues: Equatable {
    case number([Double]), text([String]), date([Double])
    public static func == (a: ColumnValues,b: ColumnValues) -> Bool {
        switch (a,b) {
        case (.number(let x),.number(let y)),(.date(let x),.date(let y)): return x.count == y.count && zip(x,y).allSatisfy{$0 == $1 || ($0.isNaN && $1.isNaN)}
        case (.text(let x),.text(let y)): return x == y
        default: return false
        }
    }
}
extension ColumnValues: Codable {
    private enum CodingKeys: String, CodingKey { case kind, values }
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .number(let values): try container.encode("number",forKey:.kind); try container.encode(values.map { $0.isNaN ? nil : $0 },forKey:.values)
        case .date(let values): try container.encode("date",forKey:.kind); try container.encode(values.map { $0.isNaN ? nil : $0 },forKey:.values)
        case .text(let values): try container.encode("text",forKey:.kind); try container.encode(values,forKey:.values)
        }
    }
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try container.decode(String.self,forKey:.kind)
        switch kind {
        case "number": self = .number(try container.decode([Double?].self,forKey:.values).map{$0 ?? .nan})
        case "date": self = .date(try container.decode([Double?].self,forKey:.values).map{$0 ?? .nan})
        default: self = .text(try container.decode([String].self,forKey:.values))
        }
    }
}
public enum ColumnFormat: Codable, Equatable {
    case automatic(significant: Int), decimal(places: Int), scientific(places: Int), text
    case date(pattern: String), month(short: Bool), weekday(short: Bool)
}
public struct RowSet: Codable, Equatable {
    public var ranges: [Range<Int>] = []
    public init() {}
    public init(ranges: [Range<Int>]) { self.ranges = ranges }
    public func contains(_ row: Int) -> Bool { ranges.contains { $0.contains(row) } }
    public mutating func insert(_ row: Int) { if !contains(row) { ranges.append(row..<(row+1)); normalize() } }
    public mutating func remove(_ row: Int) { ranges = ranges.filter { !$0.contains(row) } }
    private mutating func normalize() { ranges.sort { $0.lowerBound < $1.lowerBound } }
}
public enum ColumnSource: Codable, Equatable { case user, derived(UUID) }

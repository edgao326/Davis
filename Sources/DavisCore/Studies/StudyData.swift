import Foundation

public enum ExclusionReason: String, Codable, Equatable {
    case masked, missing, outOfScope
}

public struct StudyCounts: Codable, Equatable {
    public var total: Int
    public var used: Int
    public var excluded: [ExclusionReason: Int]

    public init(total: Int, used: Int, excluded: [ExclusionReason: Int] = [:]) {
        self.total = total
        self.used = used
        self.excluded = excluded
    }

    private enum CodingKeys: String, CodingKey { case total, used, excluded }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(total, forKey: .total)
        try c.encode(used, forKey: .used)
        try encodeStudyMap(excluded, to: c.nestedUnkeyedContainer(forKey: .excluded), sortedBy: \.rawValue)
    }
}

public struct StudyData: Equatable {
    public var numeric: [StudyRole: [Double]]
    public var categorical: [StudyRole: [String]]
    public var groupOrder: [String]
    public var units: [StudyRole: String]
    public var rows: [Int]
    public var counts: StudyCounts

    public init(
        numeric: [StudyRole: [Double]] = [:], categorical: [StudyRole: [String]] = [:],
        groupOrder: [String] = [], units: [StudyRole: String] = [:], rows: [Int], counts: StudyCounts
    ) {
        self.numeric = numeric
        self.categorical = categorical
        self.groupOrder = groupOrder
        self.units = units
        self.rows = rows
        self.counts = counts
    }
}

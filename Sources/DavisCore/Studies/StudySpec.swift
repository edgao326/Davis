import Foundation

public enum StudyQuestion: String, Codable, CaseIterable {
    case summarize, summarizeByGroup, countValues, checkRelationship, compareWithValue
    case compareTwoGroups, compareGroups, testAssociation

    public var title: String {
        switch self {
        case .summarize: return "Summarize"
        case .summarizeByGroup: return "Summarize by Group"
        case .countValues: return "Count Values"
        case .checkRelationship: return "Check a Relationship"
        case .compareWithValue: return "Compare with a Value"
        case .compareTwoGroups: return "Compare Two Groups"
        case .compareGroups: return "Compare Groups"
        case .testAssociation: return "Test Association"
        }
    }

    public var prompt: String {
        switch self {
        case .summarize: return "What are the typical values and how much do they vary?"
        case .summarizeByGroup: return "How do the typical values and spread differ by group?"
        case .countValues: return "How often does each value occur?"
        case .checkRelationship: return "How do two measurements vary together?"
        case .compareWithValue: return "How does the typical value compare with a reference value?"
        case .compareTwoGroups: return "How large is the difference between two groups?"
        case .compareGroups: return "Is there evidence of a difference among the groups?"
        case .testAssociation: return "Is one category associated with another?"
        }
    }
}

public struct StudyMethodID: RawRepresentable, Codable, Hashable, ExpressibleByStringLiteral {
    public let rawValue: String

    public init(rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { self.init(rawValue: value) }

    public init(from decoder: Decoder) throws {
        self.init(rawValue: try decoder.singleValueContainer().decode(String.self))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

public enum StudyRole: String, Codable, CaseIterable {
    case response, group, x, y, first, second, weight
}

public enum StudySetting: Codable, Equatable {
    case number(Double), integer(Int), flag(Bool), choice(String)
}

/// Zero-based row indexes and inclusive value bounds, as in DataRange.
/// Value bounds use the x role when present, otherwise one-based row numbers.
public struct RowScope: Codable, Equatable {
    public static let all = RowScope()

    public var rows: Range<Int>?
    public var selection: RowSet?
    public var xMin: Double?
    public var xMax: Double?

    public init(
        rows: Range<Int>? = nil, selection: RowSet? = nil,
        xMin: Double? = nil, xMax: Double? = nil
    ) {
        self.rows = rows
        self.selection = selection
        self.xMin = xMin
        self.xMax = xMax
    }

    public static func rows(_ selection: RowSet) -> RowScope { RowScope(selection: selection) }
}

public struct StudyInput: Codable, Equatable {
    public var table: UUID
    public var roles: [StudyRole: UUID]
    public var scope: RowScope

    public init(table: UUID, roles: [StudyRole: UUID], scope: RowScope = .all) {
        self.table = table
        self.roles = roles
        self.scope = scope
    }

    private enum CodingKeys: String, CodingKey { case table, roles, scope }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(table, forKey: .table)
        try c.encode(scope, forKey: .scope)
        try encodeStudyMap(roles, to: c.nestedUnkeyedContainer(forKey: .roles), sortedBy: \.rawValue)
    }
}

public struct StudySpec: Codable, Equatable {
    public var question: StudyQuestion
    public var method: StudyMethodID
    public var input: StudyInput
    public var settings: [String: StudySetting]

    public init(
        question: StudyQuestion, method: StudyMethodID, input: StudyInput,
        settings: [String: StudySetting] = [:]
    ) {
        self.question = question
        self.method = method
        self.input = input
        self.settings = settings
    }

    private enum CodingKeys: String, CodingKey { case question, method, input, settings }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        question = try c.decode(StudyQuestion.self, forKey: .question)
        method = try c.decode(StudyMethodID.self, forKey: .method)
        input = try c.decode(StudyInput.self, forKey: .input)
        settings = try decodeStudyMap(from: c.nestedUnkeyedContainer(forKey: .settings))
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(question, forKey: .question)
        try c.encode(method, forKey: .method)
        try c.encode(input, forKey: .input)
        try encodeStudyMap(settings, to: c.nestedUnkeyedContainer(forKey: .settings), sortedBy: { $0 })
    }
}

func encodeStudyMap<Key: Encodable, Value: Encodable>(
    _ map: [Key: Value], to container: UnkeyedEncodingContainer, sortedBy key: (Key) -> String
) throws {
    var c = container
    for (k, v) in map.sorted(by: { key($0.key) < key($1.key) }) {
        try c.encode(k)
        try c.encode(v)
    }
}

func decodeStudyMap<Key: Decodable, Value: Decodable>(
    from container: UnkeyedDecodingContainer
) throws -> [Key: Value] {
    var c = container
    var map: [Key: Value] = [:]
    while !c.isAtEnd {
        let key = try c.decode(Key.self)
        map[key] = try c.decode(Value.self)
    }
    return map
}

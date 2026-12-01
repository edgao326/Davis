import Foundation

public struct StudyResult: Codable, Equatable {
    public var estimate: StudyEstimate?
    public var quantities: [StudyQuantity]
    public var tests: [StudyTest]
    public var effectSizes: [StudyQuantity]
    public var groups: [StudyGroupSummary]
    public var diagnostics: [StudyDiagnostic]
    public var warnings: [StudyWarning]
    public var counts: StudyCounts

    public init(
        estimate: StudyEstimate? = nil, quantities: [StudyQuantity] = [], tests: [StudyTest] = [],
        effectSizes: [StudyQuantity] = [], groups: [StudyGroupSummary] = [],
        diagnostics: [StudyDiagnostic] = [], warnings: [StudyWarning] = [], counts: StudyCounts
    ) {
        self.estimate = estimate
        self.quantities = quantities
        self.tests = tests
        self.effectSizes = effectSizes
        self.groups = groups
        self.diagnostics = diagnostics
        self.warnings = warnings
        self.counts = counts
    }
}

public struct StudyEstimate: Codable, Equatable {
    public var label: String
    public var value: Double
    public var unit: String?
    public var lower: Double?
    public var upper: Double?
    public var level: Double?

    public init(
        label: String, value: Double, unit: String? = nil, lower: Double? = nil,
        upper: Double? = nil, level: Double? = nil
    ) {
        self.label = label
        self.value = value
        self.unit = unit
        self.lower = lower
        self.upper = upper
        self.level = level
    }
}

public struct StudyQuantity: Codable, Equatable {
    public var id: String
    public var label: String
    public var value: Double
    public var unit: String?

    public init(id: String, label: String, value: Double, unit: String? = nil) {
        self.id = id
        self.label = label
        self.value = value
        self.unit = unit
    }
}

public struct StudyTest: Codable, Equatable {
    public var name: String
    public var statistic: Double
    public var df: Double?
    public var pValue: Double?

    public init(name: String, statistic: Double, df: Double? = nil, pValue: Double? = nil) {
        self.name = name
        self.statistic = statistic
        self.df = df
        self.pValue = pValue
    }
}

public struct StudyGroupSummary: Codable, Equatable {
    public var label: String
    public var n: Int
    public var mean: Double?
    public var sd: Double?
    public var median: Double?
    public var unit: String?

    public init(label: String, n: Int, mean: Double? = nil, sd: Double? = nil, median: Double? = nil, unit: String? = nil) {
        self.label = label
        self.n = n
        self.mean = mean
        self.sd = sd
        self.median = median
        self.unit = unit
    }
}

public struct StudyDiagnostic: Codable, Equatable {
    public var kind: String
    public var series: [String: [Double]]
    public var rowLabels: [String]?
    public var columnLabels: [String]?

    public init(
        kind: String, series: [String: [Double]], rowLabels: [String]? = nil, columnLabels: [String]? = nil
    ) {
        self.kind = kind
        self.series = series
        self.rowLabels = rowLabels
        self.columnLabels = columnLabels
    }

    private enum CodingKeys: String, CodingKey { case kind, series, rowLabels, columnLabels }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decode(String.self, forKey: .kind)
        series = try decodeStudyMap(from: c.nestedUnkeyedContainer(forKey: .series))
        rowLabels = try c.decodeIfPresent([String].self, forKey: .rowLabels)
        columnLabels = try c.decodeIfPresent([String].self, forKey: .columnLabels)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(kind, forKey: .kind)
        try encodeStudyMap(series, to: c.nestedUnkeyedContainer(forKey: .series), sortedBy: { $0 })
        try c.encodeIfPresent(rowLabels, forKey: .rowLabels)
        try c.encodeIfPresent(columnLabels, forKey: .columnLabels)
    }
}

public struct StudyWarning: Codable, Equatable {
    public var code: String
    public var message: String
    public var blocking: Bool

    public init(code: String, message: String, blocking: Bool = false) {
        self.code = code
        self.message = message
        self.blocking = blocking
    }
}

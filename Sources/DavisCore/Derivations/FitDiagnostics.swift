import Foundation

public struct FitDiagnostics: Codable, Equatable {
    public struct Interval: Codable, Equatable {
        public let parameter: String
        public let lower: Double
        public let upper: Double
    }

    /// Aligned arrays in source order; source row indices are zero-based.
    public struct Samples: Codable, Equatable {
        public let sourceRows: [Int]
        public let x: [Double]
        public let observed: [Double]
        public let fitted: [Double]
        public let residuals: [Double]
        public let weights: [Double]

        public init(sourceRows: [Int], x: [Double], observed: [Double], fitted: [Double],
            residuals: [Double], weights: [Double]
        ) {
            self.sourceRows = sourceRows
            self.x = x
            self.observed = observed
            self.fitted = fitted
            self.residuals = residuals
            self.weights = weights
        }
    }

    public let samples: Samples
    public let excludedRows: Int?
    public let weighting: FitWeighting?
    public let intervals: [Interval]
    public let intervalLevel: Double?
    public let warnings: [StudyWarning]

    public init(samples: Samples, excludedRows: Int? = nil, weighting: FitWeighting? = nil,
        intervals: [Interval] = [], intervalLevel: Double? = nil, warnings: [StudyWarning] = []
    ) {
        self.samples = samples
        self.excludedRows = excludedRows
        self.weighting = weighting
        self.intervals = intervals
        self.intervalLevel = intervalLevel
        self.warnings = warnings
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(samples: try c.decode(Samples.self, forKey: .samples),
            excludedRows: try c.decodeIfPresent(Int.self, forKey: .excludedRows),
            weighting: try c.decodeIfPresent(FitWeighting.self, forKey: .weighting),
            intervals: try c.decodeIfPresent([Interval].self, forKey: .intervals) ?? [],
            intervalLevel: try c.decodeIfPresent(Double.self, forKey: .intervalLevel),
            warnings: try c.decodeIfPresent([StudyWarning].self, forKey: .warnings) ?? [])
    }
}

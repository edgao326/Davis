import Foundation

public struct AnalysisResult: Codable, Equatable {
    public var title: String
    public var parameters: [ParameterResult]
    public var statistics: [String: Double]
    public var message: String
    /// Covariance matrix (row-major) when the analysis produces one.
    public var covariance: [Double]?
    public var study: StudyResult?
    public var provenance: ResultProvenance?
    public var lastComputedAt: Date?
    public var fitDiagnostics: FitDiagnostics?

    public init(
        title: String, parameters: [ParameterResult] = [],
        statistics: [String: Double] = [:], message: String = "",
        covariance: [Double]? = nil, study: StudyResult? = nil, provenance: ResultProvenance? = nil,
        fitDiagnostics: FitDiagnostics? = nil
    ) {
        self.title = title
        self.parameters = parameters
        self.statistics = statistics
        self.message = message
        self.covariance = covariance
        self.study = study
        self.provenance = provenance
        self.fitDiagnostics = fitDiagnostics
    }
}

public struct ParameterResult: Codable, Equatable {
    public var name: String
    public var value: Double
    public var error: Double

    public init(name: String, value: Double, error: Double) {
        self.name = name
        self.value = value
        self.error = error
    }
}

public struct ResultCard: Codable, Equatable, Identifiable {
    public var id: UUID
    public var derivation: UUID?
    public var title: String
    public var result: AnalysisResult
    public var createdAt: Date?

    public init(
        id: UUID = UUID(), derivation: UUID? = nil, title: String,
        result: AnalysisResult, createdAt: Date? = nil
    ) {
        self.id = id
        self.derivation = derivation
        self.title = title
        self.result = result
        self.createdAt = createdAt
    }
}

import Foundation

public struct AnalysisResult: Codable, Equatable {
    public var title: String
    public var parameters: [ParameterResult]
    public var statistics: [String: Double]
    public var message: String = ""
    public init(title: String, parameters: [ParameterResult] = [], statistics: [String: Double] = [:], message: String = "") {
        self.title = title; self.parameters = parameters; self.statistics = statistics; self.message = message
    }
}
public struct ParameterResult: Codable, Equatable { public var name: String; public var value: Double; public var error: Double }
public struct ResultCard: Codable, Equatable, Identifiable {
    public var id: UUID
    public var derivation: UUID?
    public var title: String
    public var result: AnalysisResult
    public init(id: UUID = UUID(), derivation: UUID? = nil, title: String, result: AnalysisResult) {
        self.id = id; self.derivation = derivation; self.title = title; self.result = result
    }
}

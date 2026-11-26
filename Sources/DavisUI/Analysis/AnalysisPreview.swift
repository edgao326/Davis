import DavisCore
import Foundation

/// Non-committed preview of an analysis draft rendered as a dashed ink overlay
/// on the figure canvas.
public struct AnalysisPreviewData: Equatable {
    public var figureID: UUID
    public var layerID: UUID?
    public var points: [(Double, Double)]
    public var result: AnalysisResult?
    public var errorMessage: String?

    public init(
        figureID: UUID, layerID: UUID? = nil, points: [(Double, Double)] = [],
        result: AnalysisResult? = nil, errorMessage: String? = nil
    ) {
        self.figureID = figureID
        self.layerID = layerID
        self.points = points
        self.result = result
        self.errorMessage = errorMessage
    }

    public static func == (lhs: AnalysisPreviewData, rhs: AnalysisPreviewData) -> Bool {
        lhs.figureID == rhs.figureID && lhs.layerID == rhs.layerID
            && lhs.result == rhs.result && lhs.errorMessage == rhs.errorMessage
            && lhs.points.count == rhs.points.count
            && zip(lhs.points, rhs.points).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 }
    }
}

public struct CustomFitFunction: Codable, Equatable, Identifiable {
    public var id: String { name }
    public var name: String
    public var expression: String
    public var parameters: [String]

    public init(name: String, expression: String, parameters: [String]) {
        self.name = name
        self.expression = expression
        self.parameters = parameters
    }
}

import DavisCore
import DavisPlot
import Foundation

/// Non-committed preview of an analysis draft rendered as a dashed ink overlay
/// on the figure canvas.
public struct AnalysisPreviewData: Equatable {
    public var figureID: UUID
    public var layerID: UUID?
    public var points: [(Double, Double)]
    public var result: AnalysisResult?
    public var errorMessage: String?
    var studyPreflight: StudyPreflight?
    var xAxis: HorizontalAxis
    var yAxis: VerticalAxis

    public init(
        figureID: UUID, layerID: UUID? = nil, points: [(Double, Double)] = [],
        result: AnalysisResult? = nil, errorMessage: String? = nil,
        xAxis: HorizontalAxis = .bottom, yAxis: VerticalAxis = .left
    ) {
        self.figureID = figureID
        self.layerID = layerID
        self.points = points
        self.result = result
        self.errorMessage = errorMessage
        self.xAxis = xAxis
        self.yAxis = yAxis
    }

    public static func == (lhs: AnalysisPreviewData, rhs: AnalysisPreviewData) -> Bool {
        lhs.figureID == rhs.figureID && lhs.layerID == rhs.layerID
            && lhs.result == rhs.result && lhs.errorMessage == rhs.errorMessage
            && lhs.studyPreflight == rhs.studyPreflight
            && lhs.xAxis == rhs.xAxis && lhs.yAxis == rhs.yAxis
            && lhs.points.count == rhs.points.count
            && zip(lhs.points, rhs.points).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 }
    }

    func overlay(in scene: DavisPlot.Scene) -> SceneItem? {
        guard !points.isEmpty, let geom = scene.layers.first(where: { layerID == nil || $0.layerID == layerID })
        else { return nil }
        let xMap = xAxis == .top ? geom.topMap : geom.bottomMap
        let yMap = yAxis == .right ? geom.rightMap : geom.leftMap
        var path = ScenePath()
        var started = false
        for pt in points {
            guard let px = xMap.toPlot(pt.0), let py = yMap.toPlot(pt.1) else {
                started = false
                continue
            }
            let p = CGPoint(x: px, y: py)
            if started { path.line(to: p) } else { path.move(to: p); started = true }
        }
        return SceneItem(
            element: .figure, shape: .path(path),
            stroke: StrokeStyle(color: FigureTheme.plain.ink, width: FigureTheme.plain.lineWidth, dash: .dashed),
            clip: geom.plotRect)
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

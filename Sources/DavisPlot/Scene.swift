import CoreGraphics
import DavisCore
import Foundation

/// Supplies table and matrix data to `DavisPlot` (architecture §11).
public protocol DataProvider {
    func table(_ id: UUID) -> Table?
    func matrix(_ id: UUID) -> Matrix?
}

extension ProjectState: DataProvider {
    public func table(_ id: UUID) -> Table? {
        tables[id] ?? figures.values.lazy.compactMap(\.diagnosticSource)
            .first { $0.tableID == id }?.resolveTable(in: self)
    }
    public func matrix(_ id: UUID) -> Matrix? { matrices[id] }
}

struct DiagnosticDataProvider: DataProvider {
    let id: UUID
    let resolved: Table?
    let base: DataProvider

    static func prepare(_ data: DataProvider, for figure: Figure) -> DataProvider {
        guard let source = figure.diagnosticSource, let state = data as? ProjectState else { return data }
        return Self(id: source.tableID, resolved: source.resolveTable(in: state), base: data)
    }

    func table(_ id: UUID) -> Table? { id == self.id ? resolved : base.table(id) }
    func matrix(_ id: UUID) -> Matrix? { base.matrix(id) }
}

/// Stroke appearance for a `SceneItem`.
public struct StrokeStyle: Equatable {
    public var color: RGBA
    public var width: Double
    public var dash: DashStyle
    public var lineJoin: CGLineJoin
    public var lineCap: CGLineCap

    public init(
        color: RGBA, width: Double, dash: DashStyle = .solid,
        lineJoin: CGLineJoin = .round, lineCap: CGLineCap = .butt
    ) {
        self.color = color
        self.width = width
        self.dash = dash
        self.lineJoin = lineJoin
        self.lineCap = lineCap
    }
}

/// Geometric primitive drawn by `CGSceneRenderer` and `SVGSceneWriter`.
public enum SceneShape {
    case path(ScenePath)
    case text(TextBlock, anchor: CGPoint, alignment: TextAlignment, angle: Double)
    case image(CGImage, CGRect)
}

/// One element of a `Scene` display list (architecture §11).
public struct SceneItem {
    public var element: ElementRef
    public var shape: SceneShape
    public var stroke: StrokeStyle?
    public var fill: RGBA?
    public var clip: CGRect?

    public init(
        element: ElementRef, shape: SceneShape, stroke: StrokeStyle? = nil,
        fill: RGBA? = nil, clip: CGRect? = nil
    ) {
        self.element = element
        self.shape = shape
        self.stroke = stroke
        self.fill = fill
        self.clip = clip
    }
}

/// Resolved geometry for one layer, carried on `Scene` for hit testing and tools.
public struct LayerGeometry: Equatable {
    public var layerID: UUID
    public var frameRect: CGRect
    public var plotRect: CGRect
    public var bottom: ScaleMap
    public var left: ScaleMap
    public var top: ScaleMap
    public var right: ScaleMap

    public var bottomMap: ScaleMap { bottom }
    public var leftMap: ScaleMap { left }
    public var topMap: ScaleMap { top }
    public var rightMap: ScaleMap { right }

    public init(
        layerID: UUID, frameRect: CGRect, plotRect: CGRect,
        bottom: ScaleMap, left: ScaleMap, top: ScaleMap, right: ScaleMap
    ) {
        self.layerID = layerID
        self.frameRect = frameRect
        self.plotRect = plotRect
        self.bottom = bottom
        self.left = left
        self.top = top
        self.right = right
    }
}

/// Complete display list for a figure (architecture §11).
public struct Scene {
    public var size: CGSize
    public var items: [SceneItem]
    public var layers: [LayerGeometry]

    public init(size: CGSize, items: [SceneItem] = [], layers: [LayerGeometry] = []) {
        self.size = size
        self.items = items
        self.layers = layers
    }
}

import Foundation

public enum XYZPlotStyle: String, Codable, CaseIterable {
    case scatter, line, bars
}

public struct SurfaceFunction: Codable, Equatable {
    public var expression: String
    public var xFrom: Double
    public var xTo: Double
    public var yFrom: Double
    public var yTo: Double
    public var columns: Int
    public var rows: Int

    public init(
        expression: String, xFrom: Double, xTo: Double, yFrom: Double, yTo: Double,
        columns: Int = 41, rows: Int = 41
    ) {
        self.expression = expression
        self.xFrom = xFrom
        self.xTo = xTo
        self.yFrom = yFrom
        self.yTo = yTo
        self.columns = columns
        self.rows = rows
    }
}

public enum Plot3DSource: Codable, Equatable {
    case matrix(UUID)
    case function(SurfaceFunction)
    case columns(table: UUID, x: UUID, y: UUID, z: UUID, style: XYZPlotStyle)

    public var dependency: NodeRef? {
        switch self {
        case .matrix(let id): return .matrix(id)
        case .columns(let id, _, _, _, _): return .table(id)
        case .function: return nil
        }
    }
}

public struct Plot3DCamera: Codable, Equatable {
    public var azimuth = -35.0
    public var elevation = 27.0
    public var zoom = 1.0

    public init() {}

    public mutating func rotate(horizontal: Double, vertical: Double) {
        azimuth = (azimuth + horizontal).truncatingRemainder(dividingBy: 360)
        elevation = min(89, max(-89, elevation + vertical))
    }

    public mutating func magnify(by factor: Double) {
        zoom = min(3, max(0.4, zoom * factor))
    }
}

public struct Plot3D: Codable, Equatable {
    public var source: Plot3DSource
    public var camera = Plot3DCamera()
    public var xTitle: String?
    public var yTitle: String?
    public var zTitle: String?
    public var colorMap = ColorMapStyle()
    public var showsAxes = true
    public var showsColorLegend = true

    public init(source: Plot3DSource) {
        self.source = source
    }
}

import Foundation

public struct RGBA: Equatable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var alpha: Double

    public init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) {
        red = r
        green = g
        blue = b
        alpha = a
    }

    public init?(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("#") { text.removeFirst() }
        guard text.count == 6 || text.count == 8,
            let packed = UInt64(text, radix: 16)
        else { return nil }
        let hasAlpha = text.count == 8
        let shift = hasAlpha ? 8 : 0
        red = Double((packed >> (16 + shift)) & 0xFF) / 255
        green = Double((packed >> (8 + shift)) & 0xFF) / 255
        blue = Double((packed >> shift) & 0xFF) / 255
        alpha = hasAlpha ? Double(packed & 0xFF) / 255 : 1
    }

    public var hex: String {
        func byte(_ v: Double) -> Int {
            Int((min(1, max(0, v.isNaN ? 0 : v)) * 255).rounded())
        }
        return String(format: "#%02X%02X%02X%02X", byte(red), byte(green), byte(blue), byte(alpha))
    }

    public static let white = RGBA(1, 1, 1)
    public static let black = RGBA(0, 0, 0)
}

extension RGBA: Codable {
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(hex)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let value = RGBA(hex: try container.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a #RRGGBBAA colour.")
        }
        self = value
    }
}

public struct UnitRect: Codable, Equatable {
    public var x = 0.0
    public var y = 0.0
    public var width = 1.0
    public var height = 1.0

    public init() {}
    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

public enum FrameStyle: String, Codable, Equatable { case open, boxed }
public enum AxisScale: String, Codable, Equatable { case linear, log10 }
public enum TickDirection: String, Codable, Equatable { case out, `in`, both, none }

public enum AxisLabelFormat: Codable, Equatable {
    case automatic
    case decimal(Int)
    case scientific(Int)
    case date(String)
    case month
    case weekday
    case text(table: UUID, column: UUID)
}

public enum HorizontalAxis: String, Codable, Equatable { case bottom, top }
public enum VerticalAxis: String, Codable, Equatable { case left, right }
public enum DashStyle: String, Codable, Equatable { case solid, dashed, dotted, dashDot }

public enum SymbolShape: String, Codable, Equatable {
    case none, circle, square, triangleUp, diamond, triangleDown, plus, cross
    case triangleLeft, triangleRight, horizontalLine, verticalLine, starLines, star, hexagon
}

public enum VectorAnchor: String, Codable, Equatable { case tail, middle, head }

public struct LineStyle: Codable, Equatable {
    public var visible = true
    public var color = RGBA.black
    public var width = 1.0
    public var dash = DashStyle.solid

    public init() {}
    public init(visible: Bool, color: RGBA, width: Double, dash: DashStyle = .solid) {
        self.visible = visible
        self.color = color
        self.width = width
        self.dash = dash
    }
}

public struct SymbolStyle: Codable, Equatable {
    public var visible = true
    public var shape = SymbolShape.circle
    public var size = 5.0
    public var fill = RGBA.black
    public var edge = RGBA.black
    public var edgeWidth = 0.0
}

public struct FillStyle: Codable, Equatable {
    public var visible = false
    public var color = RGBA.black
    public var opacity = 0.25
}

public struct ErrorBarStyle: Codable, Equatable {
    public var color: RGBA?
    public var width = 0.75
    public var cap = 3.0
    public var plus = true
    public var minus = true

    public init() {}
}

public struct BarStyle: Codable, Equatable {
    public var gapPercent = 20.0
    public var offsetPercent = 0.0
}

public struct HistogramOptions: Codable, Equatable {
    public var automatic = true
    public var binSize = 1.0
    public var begin = 0.0
    public var end = 1.0

    public init() {}
}

public struct BoxOptions: Codable, Equatable {
    public var groupedByX: Bool?
    public var boxRangeLow = 25.0
    public var boxRangeHigh = 75.0
    public var whiskerRangeLow = 5.0
    public var whiskerRangeHigh = 95.0
    public var boxWidth = 0.5
}

public struct ColorMapStyle: Codable, Equatable {
    public var name = "viridis"
    public var min: Double?
    public var max: Double?
}

public struct ContourOptions: Codable, Equatable {
    public var levels = 8
    public var lineColor: RGBA?
}

public struct VectorOptions: Codable, Equatable {
    public var headLength = 8.0
    public var headAngle = 25.0
    public var filled = true
    public var anchor = VectorAnchor.tail
}

public struct SeriesStyle: Codable, Equatable {
    public var line = LineStyle()
    public var symbol = SymbolStyle()
    public var fill = FillStyle()
    public var errorBars = ErrorBarStyle()
    public var bars = BarStyle()
    public var histogram = HistogramOptions()
    public var box = BoxOptions()
    public var colorMap = ColorMapStyle()
    public var contour = ContourOptions()
    public var vector = VectorOptions()
}

public enum SeriesKind: String, Codable, Equatable {
    case line, scatter, lineSymbol, dropLines, spline, stepsVertical, stepsHorizontal
    case columns, bars, area, pie, vectorsXYXY, vectorsXYAM, histogram, box
    case heatmap, contour, contourFilled, grayscale
}

public enum FunctionSource: Codable, Equatable {
    case cartesian(expression: String, from: Double, to: Double, points: Int)
    case parametric(x: String, y: String, from: Double, to: Double, points: Int)
    case polar(r: String, theta: String, from: Double, to: Double, points: Int)
}

public enum SeriesSource: Codable, Equatable {
    case columns(table: UUID, x: UUID?, y: UUID, xError: UUID?, yError: UUID?, extra: [UUID])
    case function(FunctionSource)
    case matrix(UUID)
}

public struct Series: Codable, Equatable {
    public var id: UUID
    public var label: String
    public var kind: SeriesKind
    public var source: SeriesSource
    public var xAxis = HorizontalAxis.bottom
    public var yAxis = VerticalAxis.left
    public var visible = true
    public var rows: Range<Int>?
    public var explicitColumnBindings: Bool?
    public var style = SeriesStyle()

    public init(id: UUID, label: String, kind: SeriesKind, source: SeriesSource) {
        self.id = id
        self.label = label
        self.kind = kind
        self.source = source
    }
}

public enum LegendPosition: Codable, Equatable {
    case topLeft, topRight, bottomLeft, bottomRight
    case custom(x: Double, y: Double)
}

public struct Legend: Codable, Equatable {
    public var visible = true
    public var position = LegendPosition.topRight
    public var columns = 1
    public var framed = false
    public var font: FigureFont?
    public var textColor: RGBA?
    public var background: RGBA?
    public var labels: [UUID: String]?

    public init() {}
}

public struct FigureFont: Codable, Equatable {
    public var family: String
    public var size: Double
    public var bold: Bool
    public var italic: Bool

    public init(family: String, size: Double, bold: Bool = false, italic: Bool = false) {
        self.family = family
        self.size = size
        self.bold = bold
        self.italic = italic
    }
}

public struct TextAnnotation: Codable, Equatable {
    public var id = UUID()
    public var text = ""
    public var x = 0.0
    public var y = 0.0
    public var pageCoordinates = false

    public init() {}
    public init(text: String, x: Double = 0, y: Double = 0, pageCoordinates: Bool = false) {
        self.text = text
        self.x = x
        self.y = y
        self.pageCoordinates = pageCoordinates
    }
}

public struct LineAnnotation: Codable, Equatable {
    public var id = UUID()
    public var x1 = 0.0
    public var y1 = 0.0
    public var x2 = 0.0
    public var y2 = 0.0
    public var arrowHead = false
    public var pageCoordinates = false

    public init() {}
}

public struct ImageAnnotation: Codable, Equatable {
    public var id = UUID()
    public var data = Data()
    public var x = 0.0
    public var y = 0.0
    public var width = 1.0
    public var height = 1.0
    public var pageCoordinates = false

    public init() {}
}

public enum Annotation: Codable, Equatable {
    case text(TextAnnotation)
    case line(LineAnnotation)
    case image(ImageAnnotation)

    public var id: UUID {
        switch self {
        case .text(let a): return a.id
        case .line(let a): return a.id
        case .image(let a): return a.id
        }
    }
}

public struct Axis: Codable, Equatable {
    public var visible = true
    public var title = ""
    public var titleFont: FigureFont?
    public var tickFont: FigureFont?
    public var scale = AxisScale.linear
    public var autoRange = true
    public var min = 0.0
    public var max = 1.0
    public var inverted = false
    public var majorStep: Double?
    public var minorCount: Int?
    public var tickDirection = TickDirection.out
    public var labelsVisible = true
    public var labelFormat = AxisLabelFormat.automatic
    public var labelRotation = 0.0
    public var color = RGBA.black
    public var lineWidth = 0.75
    public var majorGrid: LineStyle?
    public var minorGrid: LineStyle?

    public init() {}
}

public struct Layer: Codable, Equatable {
    public var id: UUID
    public var frame = UnitRect()
    public var title = ""
    public var titleFont: FigureFont?
    public var frameStyle = FrameStyle.open
    public var plotFill: RGBA?
    public var bottom = Axis()
    public var left = Axis()
    public var top = Axis()
    public var right = Axis()
    public var series: [Series] = []
    public var legend = Legend()
    public var annotations: [Annotation] = []

    public init(id: UUID) {
        self.id = id
        top.visible = false
        right.visible = false
    }

    public init(id: UUID, theme: FigureTheme?) {
        self.init(id: id)
        if let theme { applyAppearance(theme) }
    }
}

public struct Figure: Codable, Equatable {
    public var id: UUID
    public var name: String
    public var label = ""
    public var width = 432.0
    public var height = 324.0
    public var baseFontSize = 10.0
    public var fontFamily = "Helvetica Neue"
    public var themeName: String?
    public var background = RGBA.white
    public var layers: [Layer]
    public var alignPlotAreas = true
    public var plot3D: Plot3D?
    public var diagnosticSource: DiagnosticFigureSource?
    public var revision: UInt64 = 0

    public init(id: UUID, name: String) {
        self.id = id
        self.name = name
        layers = [Layer(id: UUID())]
    }

    public init(id: UUID, name: String, theme: FigureTheme) {
        self.init(id: id, name: name)
        themeName = theme.name
        fontFamily = theme.fontFamily
        baseFontSize = theme.baseFontSize
        background = theme.page
        layers[0].applyAppearance(theme)
    }
}

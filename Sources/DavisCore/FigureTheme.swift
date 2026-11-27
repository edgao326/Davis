import Foundation

/// A named figure size: width and height in points plus the base font size.
public struct FigureSizePreset: Codable, Equatable {
    public var name: String
    public var width: Double
    public var height: Double
    public var baseFontSize: Double

    public init(name: String, width: Double, height: Double, baseFontSize: Double) {
        self.name = name
        self.width = width
        self.height = height
        self.baseFontSize = baseFontSize
    }

    static func millimetres(_ value: Double) -> Double {
        value * 72 / 25.4
    }

    public static let `default` = FigureSizePreset(
        name: "Default", width: 432, height: 324,
        baseFontSize: 10)
    public static let singleColumn = FigureSizePreset(
        name: "Single column",
        width: millimetres(89), height: millimetres(67),
        baseFontSize: 7)
    public static let oneAndHalfColumn = FigureSizePreset(
        name: "1.5 column",
        width: millimetres(120), height: millimetres(90),
        baseFontSize: 8)
    public static let doubleColumn = FigureSizePreset(
        name: "Double column",
        width: millimetres(183), height: millimetres(110),
        baseFontSize: 8)
    public static let square = FigureSizePreset(
        name: "Square",
        width: millimetres(89), height: millimetres(89),
        baseFontSize: 7)
    public static let slide = FigureSizePreset(
        name: "Slide 16:9",
        width: millimetres(254), height: millimetres(143),
        baseFontSize: 14)

    public static let builtins: [FigureSizePreset] = [
        .default, .singleColumn, .oneAndHalfColumn, .doubleColumn, .square, .slide,
    ]

    public static func named(_ name: String) -> FigureSizePreset? {
        builtins.first { $0.name == name }
    }
}

/// The figure appearance tokens shared by the native preview and exports.
public struct FigureTheme: Codable, Equatable {
    public var name: String
    public var page = RGBA(1, 1, 1)
    public var ink = RGBA(0x1A / 255.0, 0x1A / 255.0, 0x1A / 255.0)
    public var fontFamily = "Helvetica Neue"
    public var baseFontSize = 10.0
    public var axisLineWidth = 0.75
    public var majorTickLength = 4.0
    public var minorTickLength = 2.0
    public var tickWidth = 0.75
    public var tickDirection = TickDirection.out
    /// Open: bottom and left axes only. Boxed: all four spines; top and right
    /// mirror the ticks without labels.
    public var frameStyle = FrameStyle.open
    public var majorGrid: LineStyle?
    public var seriesColors: [RGBA]
    public var lineWidth = 1.25
    public var symbolSize = 5.0
    public var symbolCycle: [SymbolShape]
    public var lineSymbolLineWidth = 1.0
    public var lineSymbolSize = 4.5
    public var barGapPercent = 20.0
    public var areaOpacity = 0.25
    public var histogramEdgeWidth = 0.5
    public var errorBarWidth = 0.75
    public var errorBarCap = 3.0
    /// Fit and function curves: ink; further curves on the same data cycle these.
    public var curveDashes: [DashStyle] = [.solid, .dashed, .dotted]
    public var legendInset = 8.0
    public var legendSample = 20.0
    public var legendRowGap = 3.0
    public var colorMap = "viridis"

    public init(name: String, seriesColors: [RGBA], symbolCycle: [SymbolShape]) {
        self.name = name
        self.seriesColors = seriesColors
        self.symbolCycle = symbolCycle
    }
}

extension FigureTheme {
    private static func hex(_ string: String) -> RGBA {
        RGBA(hex: string) ?? .black
    }

    /// The colour-blind-safe series palette of UI design §9, in order.
    public static let seriesPalette: [RGBA] = [
        "#0072B2", "#D55E00", "#009E73", "#CC79A7", "#E69F00", "#56B4E9", "#666666",
    ].map { hex($0) }

    public static let symbolCycle: [SymbolShape] = [
        .circle, .square, .triangleUp, .diamond, .triangleDown, .plus, .cross,
    ]

    public static var plain: FigureTheme {
        FigureTheme(name: "Plain", seriesColors: seriesPalette, symbolCycle: symbolCycle)
    }

    public static let modern: FigureTheme = {
        var theme = plain
        theme.name = "Modern"
        theme.ink = hex("#344054")
        theme.fontFamily = "Avenir Next"
        theme.axisLineWidth = 0.65
        theme.minorTickLength = 1
        theme.majorGrid = LineStyle(visible: true, color: hex("#DFE5ED"), width: 0.55)
        theme.seriesColors = [
            "#386CBD", "#BC591C", "#167B6B", "#9B5892", "#9A711C", "#397E9D", "#626E80",
        ].map { hex($0) }
        theme.lineWidth = 1.55
        theme.symbolSize = 5.5
        theme.lineSymbolLineWidth = 1.35
        theme.lineSymbolSize = 4.75
        theme.barGapPercent = 28
        theme.areaOpacity = 0.18
        theme.legendInset = 10
        theme.legendSample = 16
        theme.legendRowGap = 4
        return theme
    }()

    public static var boxed: FigureTheme {
        var theme = plain
        theme.name = "Boxed"
        theme.frameStyle = .boxed
        theme.tickDirection = .in
        return theme
    }

    public static var grid: FigureTheme {
        var theme = plain
        theme.name = "Grid"
        theme.majorGrid = LineStyle(visible: true, color: hex("#DDDDDD"), width: 0.5)
        return theme
    }

    public static var presentation: FigureTheme {
        var theme = plain
        theme.name = "Presentation"
        theme.baseFontSize = 14
        theme.axisLineWidth *= 1.6
        theme.tickWidth *= 1.6
        theme.lineWidth *= 1.6
        theme.lineSymbolLineWidth *= 1.6
        theme.errorBarWidth *= 1.6
        theme.symbolSize = 8
        theme.lineSymbolSize = 8
        return theme
    }

    public static var builtins: [FigureTheme] { [.plain, .boxed, .grid, .presentation] }

    public static var selectable: [FigureTheme] { [.modern] + builtins }

    public static func named(_ name: String?) -> FigureTheme {
        selectable.first { $0.name == name } ?? .plain
    }

    /// The six size presets of UI design §9.
    public static var sizePresets: [FigureSizePreset] { FigureSizePreset.builtins }

    public func color(at index: Int) -> RGBA {
        seriesColors[index % max(seriesColors.count, 1)]
    }

    public func symbol(at index: Int) -> SymbolShape {
        symbolCycle[index % max(symbolCycle.count, 1)]
    }
}

extension Layer {
    mutating func applyAppearance(_ theme: FigureTheme) {
        frameStyle = theme.frameStyle
        let valueAxisOnly = theme == .modern
        let horizontalBars = series.contains { $0.visible && $0.kind == .bars }
        bottom.applyAppearance(theme, majorGrid: !valueAxisOnly || horizontalBars ? theme.majorGrid : nil)
        left.applyAppearance(theme, majorGrid: !valueAxisOnly || !horizontalBars ? theme.majorGrid : nil)
        top.applyAppearance(theme, majorGrid: valueAxisOnly ? nil : theme.majorGrid)
        right.applyAppearance(theme, majorGrid: valueAxisOnly ? nil : theme.majorGrid)
        bottom.visible = true
        left.visible = true
        top.visible = frameStyle == .boxed
        right.visible = frameStyle == .boxed
        top.labelsVisible = frameStyle != .boxed
        right.labelsVisible = frameStyle != .boxed
    }
}

extension Axis {
    fileprivate mutating func applyAppearance(_ theme: FigureTheme, majorGrid: LineStyle?) {
        titleFont = nil
        tickFont = nil
        color = theme.ink
        lineWidth = theme.axisLineWidth
        tickDirection = theme.tickDirection
        self.majorGrid = majorGrid
        minorGrid = nil
    }
}

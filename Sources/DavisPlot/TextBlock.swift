import DavisCore
import Foundation

/// A single styled run inside a `TextBlock`.
public struct TextRun: Equatable {
    public var text: String
    public var fontSize: Double
    public var bold: Bool
    public var italic: Bool
    /// Baseline shift in points (+ upward for superscripts, - downward for subscripts).
    public var baselineShift: Double

    public init(
        text: String, fontSize: Double, bold: Bool = false, italic: Bool = false,
        baselineShift: Double = 0
    ) {
        self.text = text
        self.fontSize = fontSize
        self.bold = bold
        self.italic = italic
        self.baselineShift = baselineShift
    }
}

/// Alignment of a `TextBlock` relative to its anchor point.
public struct TextAlignment: Equatable {
    public enum Horizontal: Equatable { case leading, center, trailing }
    public enum Vertical: Equatable { case baseline, middle, top, bottom }

    public var horizontal: Horizontal
    public var vertical: Vertical

    public init(horizontal: Horizontal = .leading, vertical: Vertical = .baseline) {
        self.horizontal = horizontal
        self.vertical = vertical
    }
}

/// Parsed figure text ready for CoreText measurement, CG drawing, and SVG export.
public struct TextBlock: Equatable {
    public var runs: [TextRun]
    public var fontFamily: String
    public var color: RGBA

    public init(runs: [TextRun], fontFamily: String = "Helvetica Neue", color: RGBA = .black) {
        self.runs = runs
        self.fontFamily = fontFamily
        self.color = color
    }

    public var plainText: String {
        runs.map(\.text).joined()
    }

    public var isEmpty: Bool {
        runs.allSatisfy { $0.text.isEmpty }
    }
}

import CoreGraphics
import CoreText
import DavisCore
import Foundation

/// Measured typographic bounds of a `TextBlock`.
public struct TextMetrics: Equatable {
    public var width: Double
    public var ascent: Double
    public var descent: Double
    public var height: Double { ascent + descent }

    public static let zero = TextMetrics(width: 0, ascent: 0, descent: 0)
}

/// Measures and constructs CoreText lines for `TextBlock`s without importing AppKit.
public enum TextMeasurer {
    public static func font(
        family: String, size: Double, bold: Bool, italic: Bool
    ) -> CTFont {
        let base = CTFontCreateWithName(family as CFString, CGFloat(size), nil)
        var traits: CTFontSymbolicTraits = []
        if bold { traits.insert(.boldTrait) }
        if italic { traits.insert(.italicTrait) }
        guard !traits.isEmpty else { return base }
        return CTFontCreateCopyWithSymbolicTraits(base, CGFloat(size), nil, traits, traits) ?? base
    }

    public static func line(for run: TextRun, family: String, color: RGBA) -> CTLine {
        let ctFont = font(family: family, size: run.fontSize, bold: run.bold, italic: run.italic)
        let cgColor = CGColor(
            srgbRed: CGFloat(color.red), green: CGFloat(color.green),
            blue: CGFloat(color.blue), alpha: CGFloat(color.alpha))
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): ctFont,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): cgColor,
        ]
        let attributed = NSAttributedString(string: run.text, attributes: attrs)
        return CTLineCreateWithAttributedString(attributed)
    }

    public static func measure(_ block: TextBlock) -> TextMetrics {
        guard !block.runs.isEmpty else { return .zero }
        var totalWidth = 0.0
        var maxAscent = 0.0
        var maxDescent = 0.0
        for run in block.runs {
            let ctLine = line(for: run, family: block.fontFamily, color: block.color)
            var ascent: CGFloat = 0
            var descent: CGFloat = 0
            var leading: CGFloat = 0
            let w = CTLineGetTypographicBounds(ctLine, &ascent, &descent, &leading)
            totalWidth += w
            maxAscent = max(maxAscent, Double(ascent) + run.baselineShift)
            maxDescent = max(maxDescent, Double(descent) - run.baselineShift)
        }
        return TextMetrics(width: totalWidth, ascent: maxAscent, descent: max(0, maxDescent))
    }

    /// Bounding box of a rotated text block in page coordinates.
    public static func boundingBox(
        _ block: TextBlock, anchor: CGPoint, alignment: TextAlignment, angle: Double
    ) -> CGRect {
        let m = measure(block)
        let dx: CGFloat
        switch alignment.horizontal {
        case .leading: dx = 0
        case .center: dx = -CGFloat(m.width) / 2
        case .trailing: dx = -CGFloat(m.width)
        }
        let dy: CGFloat
        switch alignment.vertical {
        case .baseline: dy = 0
        case .middle: dy = -CGFloat(m.ascent - m.descent) / 2
        case .top: dy = -CGFloat(m.ascent)
        case .bottom: dy = CGFloat(m.descent)
        }
        let local = CGRect(
            x: dx, y: dy - CGFloat(m.descent),
            width: CGFloat(m.width), height: CGFloat(m.height))
        if abs(angle) < 1e-9 {
            return local.offsetBy(dx: anchor.x, dy: anchor.y)
        }
        let t = CGAffineTransform(translationX: anchor.x, y: anchor.y)
            .rotated(by: CGFloat(angle))
        return local.applying(t)
    }
}

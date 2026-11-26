import CoreGraphics
import CoreText
import DavisCore
import Foundation

/// Draws a `Scene` into any `CGContext` (screen, PDF, or bitmap PNG) without AppKit.
public enum CGSceneRenderer {
    public static func draw(_ scene: Scene, in ctx: CGContext, skipBackground: Bool = false) {
        for item in scene.items {
            if skipBackground, item.element == .figure { continue }
            ctx.saveGState()
            if let clip = item.clip {
                ctx.clip(to: clip)
            }
            switch item.shape {
            case .path(let scenePath):
                drawPath(scenePath, fill: item.fill, stroke: item.stroke, in: ctx)
            case .text(let block, let anchor, let alignment, let angle):
                drawText(block, anchor: anchor, alignment: alignment, angle: angle, in: ctx)
            case .image(let image, let rect):
                ctx.interpolationQuality = .none
                ctx.draw(image, in: rect)
            }
            ctx.restoreGState()
        }
    }

    private static func drawPath(
        _ scenePath: ScenePath, fill: RGBA?, stroke: StrokeStyle?, in ctx: CGContext
    ) {
        guard !scenePath.isEmpty else { return }
        let cgPath = scenePath.cgPath
        if let fill {
            ctx.addPath(cgPath)
            ctx.setFillColor(cgColor(fill))
            ctx.fillPath()
        }
        if let stroke, stroke.width > 0 {
            ctx.addPath(cgPath)
            ctx.setStrokeColor(cgColor(stroke.color))
            ctx.setLineWidth(CGFloat(stroke.width))
            ctx.setLineJoin(stroke.lineJoin)
            ctx.setLineCap(stroke.lineCap)
            let pattern = dashPattern(stroke.dash)
            if !pattern.isEmpty {
                ctx.setLineDash(phase: 0, lengths: pattern)
            }
            ctx.strokePath()
        }
    }

    private static func drawText(
        _ block: TextBlock, anchor: CGPoint, alignment: TextAlignment, angle: Double,
        in ctx: CGContext
    ) {
        guard !block.runs.isEmpty else { return }
        let metrics = TextMeasurer.measure(block)
        let dx: CGFloat
        switch alignment.horizontal {
        case .leading: dx = 0
        case .center: dx = -CGFloat(metrics.width) / 2
        case .trailing: dx = -CGFloat(metrics.width)
        }
        let dy: CGFloat
        switch alignment.vertical {
        case .baseline: dy = 0
        case .middle: dy = -CGFloat(metrics.ascent - metrics.descent) / 2
        case .top: dy = -CGFloat(metrics.ascent)
        case .bottom: dy = CGFloat(metrics.descent)
        }

        ctx.saveGState()
        ctx.translateBy(x: anchor.x, y: anchor.y)
        if abs(angle) > 1e-9 {
            ctx.rotate(by: CGFloat(angle))
        }
        ctx.textMatrix = .identity

        var cursorX = dx
        for run in block.runs where !run.text.isEmpty {
            let line = TextMeasurer.line(for: run, family: block.fontFamily, color: block.color)
            ctx.textPosition = CGPoint(x: cursorX, y: dy + CGFloat(run.baselineShift))
            CTLineDraw(line, ctx)
            cursorX += CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        }
        ctx.restoreGState()
    }

    private static func cgColor(_ c: RGBA) -> CGColor {
        CGColor(
            srgbRed: CGFloat(c.red), green: CGFloat(c.green),
            blue: CGFloat(c.blue), alpha: CGFloat(c.alpha))
    }

    public static func dashPattern(_ style: DashStyle) -> [CGFloat] {
        switch style {
        case .solid: return []
        case .dashed: return [4, 2]
        case .dotted: return [1, 2]
        case .dashDot: return [4, 2, 1, 2]
        }
    }
}

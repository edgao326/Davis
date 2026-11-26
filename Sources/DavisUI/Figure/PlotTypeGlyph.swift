import DavisCore
import SwiftUI

/// Code-drawn miniature vector glyph for each plot type in the Plot Gallery (UI §8.5, part-3 M6).
public struct PlotTypeGlyph: View {
    public let kind: SeriesKind

    public init(kind: SeriesKind) {
        self.kind = kind
    }

    public var body: some View {
        Canvas { ctx, size in
            let pad: CGFloat = 5
            let w = size.width - pad * 2
            let h = size.height - pad * 2
            func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
                CGPoint(x: pad + nx * w, y: pad + (1 - ny) * h)
            }
            let ink = Color.primary
            let accent = Color.accentColor

            // Axes L-frame (except pie & heatmap)
            if kind != .pie && kind != .heatmap && kind != .grayscale {
                var frame = Path()
                frame.move(to: pt(0, 1))
                frame.addLine(to: pt(0, 0))
                frame.addLine(to: pt(1, 0))
                ctx.stroke(frame, with: .color(ink.opacity(0.45)), lineWidth: 1)
            }

            let pts: [(CGFloat, CGFloat)] = [(0.1, 0.25), (0.35, 0.72), (0.65, 0.45), (0.9, 0.85)]

            switch kind {
            case .line, .spline, .lineSymbol:
                var p = Path()
                p.move(to: pt(pts[0].0, pts[0].1))
                for q in pts.dropFirst() { p.addLine(to: pt(q.0, q.1)) }
                ctx.stroke(p, with: .color(accent), lineWidth: 1.5)
                if kind == .lineSymbol {
                    for q in pts {
                        let c = pt(q.0, q.1)
                        ctx.fill(Path(ellipseIn: CGRect(x: c.x - 2, y: c.y - 2, width: 4, height: 4)), with: .color(accent))
                    }
                }
            case .scatter:
                for q in pts {
                    let c = pt(q.0, q.1)
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 2.2, y: c.y - 2.2, width: 4.4, height: 4.4)), with: .color(accent))
                }
            case .stepsVertical, .stepsHorizontal:
                var p = Path()
                p.move(to: pt(pts[0].0, pts[0].1))
                for i in 1..<pts.count {
                    p.addLine(to: pt(pts[i].0, pts[i - 1].1))
                    p.addLine(to: pt(pts[i].0, pts[i].1))
                }
                ctx.stroke(p, with: .color(accent), lineWidth: 1.5)
            case .dropLines:
                for q in pts {
                    var p = Path()
                    p.move(to: pt(q.0, 0))
                    p.addLine(to: pt(q.0, q.1))
                    ctx.stroke(p, with: .color(accent), lineWidth: 1.2)
                    let c = pt(q.0, q.1)
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 2, y: c.y - 2, width: 4, height: 4)), with: .color(accent))
                }
            case .area:
                var p = Path()
                p.move(to: pt(pts[0].0, 0))
                for q in pts { p.addLine(to: pt(q.0, q.1)) }
                p.addLine(to: pt(pts.last!.0, 0))
                p.closeSubpath()
                ctx.fill(p, with: .color(accent.opacity(0.28)))
                ctx.stroke(p, with: .color(accent), lineWidth: 1.2)
            case .columns, .histogram:
                let hs: [CGFloat] = [0.35, 0.78, 0.55, 0.9]
                for (i, bh) in hs.enumerated() {
                    let x = pad + (0.08 + CGFloat(i) * 0.22) * w
                    let bw = w * 0.16
                    let r = CGRect(x: x, y: pad + (1 - bh) * h, width: bw, height: bh * h)
                    ctx.fill(Path(r), with: .color(accent.opacity(0.75)))
                }
            case .bars:
                let ws: [CGFloat] = [0.4, 0.82, 0.6]
                for (i, bw) in ws.enumerated() {
                    let y = pad + (0.1 + CGFloat(i) * 0.3) * h
                    let r = CGRect(x: pad + 1, y: y, width: bw * w, height: h * 0.2)
                    ctx.fill(Path(r), with: .color(accent.opacity(0.75)))
                }
            case .box:
                let bx = pad + w * 0.35
                let bw = w * 0.3
                let rect = CGRect(x: bx, y: pad + h * 0.3, width: bw, height: h * 0.4)
                ctx.stroke(Path(rect), with: .color(accent), lineWidth: 1.3)
                var wisk = Path()
                wisk.move(to: CGPoint(x: bx + bw / 2, y: pad + h * 0.1))
                wisk.addLine(to: CGPoint(x: bx + bw / 2, y: pad + h * 0.3))
                wisk.move(to: CGPoint(x: bx + bw / 2, y: pad + h * 0.7))
                wisk.addLine(to: CGPoint(x: bx + bw / 2, y: pad + h * 0.9))
                wisk.move(to: CGPoint(x: bx, y: pad + h * 0.5))
                wisk.addLine(to: CGPoint(x: bx + bw, y: pad + h * 0.5))
                ctx.stroke(wisk, with: .color(accent), lineWidth: 1.3)
            case .pie:
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let r = min(w, h) * 0.48
                var s1 = Path()
                s1.move(to: center)
                s1.addArc(center: center, radius: r, startAngle: .degrees(-90), endAngle: .degrees(50), clockwise: false)
                s1.closeSubpath()
                ctx.fill(s1, with: .color(accent))
                var s2 = Path()
                s2.move(to: center)
                s2.addArc(center: center, radius: r, startAngle: .degrees(50), endAngle: .degrees(270), clockwise: false)
                s2.closeSubpath()
                ctx.fill(s2, with: .color(accent.opacity(0.35)))
            case .vectorsXYXY, .vectorsXYAM:
                for q in [(0.15, 0.25, 0.35, 0.55), (0.5, 0.3, 0.85, 0.75)] {
                    var p = Path()
                    p.move(to: pt(q.0, q.1))
                    p.addLine(to: pt(q.2, q.3))
                    ctx.stroke(p, with: .color(accent), lineWidth: 1.4)
                }
            case .heatmap, .grayscale:
                let shades: [Double] = [0.2, 0.45, 0.7, 0.9]
                for r in 0..<2 {
                    for c in 0..<2 {
                        let rect = CGRect(
                            x: pad + CGFloat(c) * w / 2, y: pad + CGFloat(r) * h / 2,
                            width: w / 2, height: h / 2)
                        ctx.fill(Path(rect), with: .color(accent.opacity(shades[r * 2 + c])))
                    }
                }
            case .contour, .contourFilled:
                for frac in [0.22, 0.42] as [CGFloat] {
                    let rect = CGRect(
                        x: size.width / 2 - w * frac, y: size.height / 2 - h * frac,
                        width: w * frac * 2, height: h * frac * 2)
                    ctx.stroke(Path(ellipseIn: rect), with: .color(accent), lineWidth: 1.2)
                }
            }
        }
        .frame(width: 44, height: 32)
    }
}

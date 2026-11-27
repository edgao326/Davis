import CoreGraphics
import DavisCore
import Foundation

/// Builds centered `ScenePath`s for plot symbols.
public enum Symbols {
    public static func isStrokeOnly(_ shape: SymbolShape) -> Bool {
        switch shape {
        case .plus, .cross, .horizontalLine, .verticalLine, .starLines: return true
        default: return false
        }
    }

    static func paint(for symbol: SymbolStyle) -> (StrokeStyle?, RGBA?) {
        let strokeOnly = isStrokeOnly(symbol.shape)
        let width = strokeOnly ? max(1, symbol.edgeWidth) : symbol.edgeWidth
        let stroke = width > 0
            ? StrokeStyle(color: strokeOnly ? symbol.fill : symbol.edge, width: width, lineJoin: .round, lineCap: .round)
            : nil
        return (stroke, strokeOnly ? nil : symbol.fill)
    }

    public static func path(for shape: SymbolShape, at center: CGPoint, size: CGFloat) -> ScenePath {
        let r = size / 2
        var p = ScenePath()
        func segment(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) {
            p.move(to: CGPoint(x: center.x + x0, y: center.y + y0))
            p.line(to: CGPoint(x: center.x + x1, y: center.y + y1))
        }
        switch shape {
        case .none:
            return p
        case .circle:
            p.addEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: size, height: size))
        case .square:
            p.addRect(CGRect(x: center.x - r, y: center.y - r, width: size, height: size))
        case .triangleUp:
            let h = r * 1.15
            p.move(to: CGPoint(x: center.x, y: center.y + h))
            p.line(to: CGPoint(x: center.x - h, y: center.y - r * 0.85))
            p.line(to: CGPoint(x: center.x + h, y: center.y - r * 0.85))
            p.close()
        case .triangleDown:
            let h = r * 1.15
            p.move(to: CGPoint(x: center.x, y: center.y - h))
            p.line(to: CGPoint(x: center.x - h, y: center.y + r * 0.85))
            p.line(to: CGPoint(x: center.x + h, y: center.y + r * 0.85))
            p.close()
        case .diamond:
            let d = r * 1.2
            p.move(to: CGPoint(x: center.x, y: center.y + d))
            p.line(to: CGPoint(x: center.x + d, y: center.y))
            p.line(to: CGPoint(x: center.x, y: center.y - d))
            p.line(to: CGPoint(x: center.x - d, y: center.y))
            p.close()
        case .plus:
            p.move(to: CGPoint(x: center.x - r, y: center.y))
            p.line(to: CGPoint(x: center.x + r, y: center.y))
            p.move(to: CGPoint(x: center.x, y: center.y - r))
            p.line(to: CGPoint(x: center.x, y: center.y + r))
        case .cross:
            let d = r * 0.85
            p.move(to: CGPoint(x: center.x - d, y: center.y - d))
            p.line(to: CGPoint(x: center.x + d, y: center.y + d))
            p.move(to: CGPoint(x: center.x - d, y: center.y + d))
            p.line(to: CGPoint(x: center.x + d, y: center.y - d))
        case .triangleLeft, .triangleRight:
            let sign: CGFloat = shape == .triangleLeft ? -1 : 1
            segment(sign * r, 0, -sign * r, r)
            p.line(to: CGPoint(x: center.x - sign * r, y: center.y - r))
            p.close()
        case .horizontalLine:
            segment(-r, 0, r, 0)
        case .verticalLine:
            segment(0, -r, 0, r)
        case .starLines:
            let d = r * 0.707
            segment(-r, 0, r, 0)
            segment(0, -r, 0, r)
            segment(-d, -d, d, d)
            segment(-d, d, d, -d)
        case .star, .hexagon:
            let count = shape == .star ? 12 : 6
            for i in 0..<count {
                let angle = CGFloat.pi / 2 + CGFloat(i) * 2 * .pi / CGFloat(count)
                let radius = shape == .star && !i.isMultiple(of: 2) ? r * 0.58 : r
                let point = CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
                if i == 0 { p.move(to: point) } else { p.line(to: point) }
            }
            p.close()
        }
        return p
    }
}

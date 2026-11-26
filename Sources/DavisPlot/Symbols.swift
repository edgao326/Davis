import CoreGraphics
import DavisCore
import Foundation

/// Builds centered `ScenePath`s for the seven plot symbol shapes (UI §9, part-3 M2).
public enum Symbols {
    public static func isStrokeOnly(_ shape: SymbolShape) -> Bool {
        shape == .plus || shape == .cross
    }

    public static func path(for shape: SymbolShape, at center: CGPoint, size: CGFloat) -> ScenePath {
        let r = size / 2
        var p = ScenePath()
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
        }
        return p
    }
}

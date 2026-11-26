import CoreGraphics
import Foundation

/// Package-owned path representation so SVG export and tests do not depend on `CGPath`
/// (architecture §11). Coordinates are in page points (bottom-left origin).
public struct ScenePath: Equatable {
    public enum Command: Equatable {
        case move(CGPoint)
        case line(CGPoint)
        case curve(cp1: CGPoint, cp2: CGPoint, to: CGPoint)
        case close
    }

    public var commands: [Command] = []

    public init(commands: [Command] = []) {
        self.commands = commands
    }

    public var isEmpty: Bool { commands.isEmpty }

    public mutating func move(to p: CGPoint) {
        commands.append(.move(p))
    }

    public mutating func line(to p: CGPoint) {
        commands.append(.line(p))
    }

    public mutating func curve(to p: CGPoint, cp1: CGPoint, cp2: CGPoint) {
        commands.append(.curve(cp1: cp1, cp2: cp2, to: p))
    }

    public mutating func close() {
        commands.append(.close)
    }

    public mutating func addRect(_ rect: CGRect) {
        move(to: CGPoint(x: rect.minX, y: rect.minY))
        line(to: CGPoint(x: rect.maxX, y: rect.minY))
        line(to: CGPoint(x: rect.maxX, y: rect.maxY))
        line(to: CGPoint(x: rect.minX, y: rect.maxY))
        close()
    }

    public mutating func addEllipse(in rect: CGRect) {
        let cx = rect.midX
        let cy = rect.midY
        let rx = rect.width / 2
        let ry = rect.height / 2
        let k = 0.5522847498307936
        let kx = rx * k
        let ky = ry * k
        move(to: CGPoint(x: cx + rx, y: cy))
        curve(
            to: CGPoint(x: cx, y: cy + ry),
            cp1: CGPoint(x: cx + rx, y: cy + ky),
            cp2: CGPoint(x: cx + kx, y: cy + ry))
        curve(
            to: CGPoint(x: cx - rx, y: cy),
            cp1: CGPoint(x: cx - kx, y: cy + ry),
            cp2: CGPoint(x: cx - rx, y: cy + ky))
        curve(
            to: CGPoint(x: cx, y: cy - ry),
            cp1: CGPoint(x: cx - rx, y: cy - ky),
            cp2: CGPoint(x: cx - kx, y: cy - ry))
        curve(
            to: CGPoint(x: cx + rx, y: cy),
            cp1: CGPoint(x: cx + kx, y: cy - ry),
            cp2: CGPoint(x: cx + rx, y: cy - ky))
        close()
    }

    public static func rect(_ rect: CGRect) -> ScenePath {
        var path = ScenePath()
        path.addRect(rect)
        return path
    }

    public static func line(from a: CGPoint, to b: CGPoint) -> ScenePath {
        var path = ScenePath()
        path.move(to: a)
        path.line(to: b)
        return path
    }

    public var cgPath: CGPath {
        let path = CGMutablePath()
        for cmd in commands {
            switch cmd {
            case .move(let p): path.move(to: p)
            case .line(let p): path.addLine(to: p)
            case .curve(let cp1, let cp2, let to):
                path.addCurve(to: to, control1: cp1, control2: cp2)
            case .close: path.closeSubpath()
            }
        }
        return path
    }

    public var boundingBox: CGRect {
        var minX = CGFloat.infinity
        var minY = CGFloat.infinity
        var maxX = -CGFloat.infinity
        var maxY = -CGFloat.infinity
        func include(_ p: CGPoint) {
            if p.x < minX { minX = p.x }
            if p.y < minY { minY = p.y }
            if p.x > maxX { maxX = p.x }
            if p.y > maxY { maxY = p.y }
        }
        for cmd in commands {
            switch cmd {
            case .move(let p), .line(let p): include(p)
            case .curve(let cp1, let cp2, let to):
                include(cp1)
                include(cp2)
                include(to)
            case .close: break
            }
        }
        guard minX.isFinite else { return .zero }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}

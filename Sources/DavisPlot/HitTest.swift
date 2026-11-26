import CoreGraphics
import Foundation

/// Hit-tests a `Scene` in page coordinates (bottom-left origin), returning the topmost matching
/// `ElementRef` within `tolerance` points (architecture §11).
public func hitTest(_ scene: Scene, at point: CGPoint, tolerance: CGFloat = 5) -> ElementRef? {
    for item in scene.items.reversed() {
        switch item.element {
        case .figure, .grid:
            continue
        default:
            break
        }
        if let clip = item.clip, !clip.insetBy(dx: -tolerance, dy: -tolerance).contains(point) {
            continue
        }
        switch item.shape {
        case .text(let block, let anchor, let alignment, let angle):
            let box = TextMeasurer.boundingBox(block, anchor: anchor, alignment: alignment, angle: angle)
            if box.insetBy(dx: -tolerance, dy: -tolerance).contains(point) {
                return item.element
            }
        case .image(_, let rect):
            if rect.insetBy(dx: -tolerance, dy: -tolerance).contains(point) {
                return item.element
            }
        case .path(let path):
            let box = path.boundingBox
            guard box.insetBy(dx: -tolerance, dy: -tolerance).contains(point) else { continue }
            if item.fill != nil, path.cgPath.contains(point) {
                return item.element
            }
            if hitTestStroke(path, at: point, tolerance: tolerance + CGFloat(item.stroke?.width ?? 1) / 2) {
                return item.element
            }
        }
    }
    return nil
}

private func hitTestStroke(_ path: ScenePath, at point: CGPoint, tolerance: CGFloat) -> Bool {
    let tolSq = tolerance * tolerance
    var current = CGPoint.zero
    var start = CGPoint.zero
    for cmd in path.commands {
        switch cmd {
        case .move(let p):
            current = p
            start = p
        case .line(let p):
            if distSqPointToSegment(point, current, p) <= tolSq { return true }
            current = p
        case .curve(_, _, let to):
            if distSqPointToSegment(point, current, to) <= tolSq { return true }
            current = to
        case .close:
            if distSqPointToSegment(point, current, start) <= tolSq { return true }
            current = start
        }
    }
    return false
}

private func distSqPointToSegment(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
    let dx = b.x - a.x
    let dy = b.y - a.y
    let lenSq = dx * dx + dy * dy
    if lenSq < 1e-9 {
        let px = p.x - a.x
        let py = p.y - a.y
        return px * px + py * py
    }
    let t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / lenSq))
    let projX = a.x + t * dx
    let projY = a.y + t * dy
    let rx = p.x - projX
    let ry = p.y - projY
    return rx * rx + ry * ry
}

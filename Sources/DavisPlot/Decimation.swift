import CoreGraphics
import Foundation

/// Min/max envelope decimation for dense line series (architecture §11, part-3 M2).
/// When `points.count > 4 * plotWidth`, buckets points across the plot width and emits
/// each bucket's minimum and maximum Y vertices in x-order (at most `4 * plotWidth * 2` vertices).
public enum Decimation {
    public static func decimate(_ points: [CGPoint], plotWidth: CGFloat) -> [CGPoint] {
        guard plotWidth.isFinite, let bucketCount = Int(exactly: ceil(max(1, plotWidth) * 4)),
            bucketCount <= (points.count - 1) / 2, !points.isEmpty
        else { return points }

        var minX = CGFloat.infinity
        var maxX = -CGFloat.infinity
        for p in points {
            if p.x < minX { minX = p.x }
            if p.x > maxX { maxX = p.x }
        }
        let span = maxX - minX
        guard span.isFinite else { return points }
        guard span > 1e-9 else {
            guard let first = points.first else { return [] }
            var lo = first
            var hi = first
            for p in points {
                if p.y < lo.y { lo = p }
                if p.y > hi.y { hi = p }
            }
            return lo == hi ? [lo] : [lo, hi]
        }

        var minPts = [CGPoint?](repeating: nil, count: bucketCount)
        var maxPts = [CGPoint?](repeating: nil, count: bucketCount)
        var minIdx = [Int](repeating: 0, count: bucketCount)
        var maxIdx = [Int](repeating: 0, count: bucketCount)

        for (i, p) in points.enumerated() {
            let norm = (p.x - minX) / span
            guard let index = Int(exactly: (norm * CGFloat(bucketCount)).rounded(.towardZero)) else { continue }
            let b = min(bucketCount - 1, max(0, index))
            if let curMin = minPts[b] {
                if p.y < curMin.y {
                    minPts[b] = p
                    minIdx[b] = i
                }
            } else {
                minPts[b] = p
                minIdx[b] = i
            }
            if let curMax = maxPts[b] {
                if p.y > curMax.y {
                    maxPts[b] = p
                    maxIdx[b] = i
                }
            } else {
                maxPts[b] = p
                maxIdx[b] = i
            }
        }

        var out: [CGPoint] = []
        out.reserveCapacity(bucketCount * 2)
        for b in 0..<bucketCount {
            guard let lo = minPts[b], let hi = maxPts[b] else { continue }
            if lo == hi {
                out.append(lo)
            } else if minIdx[b] <= maxIdx[b] {
                out.append(lo)
                out.append(hi)
            } else {
                out.append(hi)
                out.append(lo)
            }
        }
        return out
    }
}

import CoreGraphics
import DavisCore
import Foundation

/// Bidirectional mapping between data coordinates and page points along one axis.
public struct ScaleMap: Equatable {
    public var scale: AxisScale
    public var domainMin: Double
    public var domainMax: Double
    public var rangeMin: CGFloat
    public var rangeMax: CGFloat
    public var inverted: Bool

    public init(
        scale: AxisScale = .linear,
        domainMin: Double = 0, domainMax: Double = 1,
        rangeMin: CGFloat = 0, rangeMax: CGFloat = 100,
        inverted: Bool = false
    ) {
        self.scale = scale
        self.domainMin = domainMin
        self.domainMax = domainMax
        self.rangeMin = rangeMin
        self.rangeMax = rangeMax
        self.inverted = inverted
    }

    /// Maps a data value to a page coordinate, returning `nil` if non-finite or non-positive on a log axis.
    public func toPlot(_ value: Double) -> CGFloat? {
        guard value.isFinite else { return nil }
        let t: Double
        switch scale {
        case .linear:
            let span = domainMax - domainMin
            guard abs(span) > 0 else { return rangeMin }
            if span.isFinite {
                t = (value - domainMin) / span
            } else {
                t = (value / 2 - domainMin / 2) / (domainMax / 2 - domainMin / 2)
            }
        case .log10:
            guard value > 0, domainMin > 0, domainMax > 0 else { return nil }
            let lo = log10(domainMin)
            let hi = log10(domainMax)
            let span = hi - lo
            guard abs(span) > 0 else { return rangeMin }
            t = (log10(value) - lo) / span
        }
        let u = inverted ? (1.0 - t) : t
        let point = rangeMin + CGFloat(u) * (rangeMax - rangeMin)
        return point.isFinite ? point : nil
    }

    /// Maps a page coordinate back to a data value.
    public func toData(_ plot: CGFloat) -> Double {
        let span = rangeMax - rangeMin
        guard abs(span) > 0 else { return domainMin }
        let u = Double((plot - rangeMin) / span)
        let t = inverted ? (1.0 - u) : u
        switch scale {
        case .linear:
            let span = domainMax - domainMin
            return span.isFinite ? domainMin + t * span : (1 - t) * domainMin + t * domainMax
        case .log10:
            guard domainMin > 0, domainMax > 0 else { return domainMin }
            let lo = log10(domainMin)
            let hi = log10(domainMax)
            return pow(10.0, lo + t * (hi - lo))
        }
    }
}

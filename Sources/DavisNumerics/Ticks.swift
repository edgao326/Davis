import Foundation

public struct TickSet: Equatable {
    public var major: [Double]
    public var minor: [Double]
    public var step: Double

    public init(major: [Double], minor: [Double] = [], step: Double) {
        self.major = major
        self.minor = minor
        self.step = step
    }
}

public enum Ticks {
    private static let majorLimit = 500
    private static let minorLimit = 2_000

    public static func linear(min: Double, max: Double, target: Int = 5) -> TickSet {
        guard min.isFinite, max.isFinite, max >= min else { return TickSet(major: [], step: 0) }
        guard max > min, target > 0 else { return TickSet(major: [min], step: 0) }
        let span = max - min
        let divisions = Double(Swift.min(target, majorLimit / 2))
        let raw = span.isFinite ? span / divisions : max / divisions - min / divisions
        let step = niceStep(raw: raw)
        guard let ticks = stepped(min: min, max: max, step: step) else {
            return TickSet(major: [min, max], step: 0)
        }
        let digits = Int(exactly: Swift.max(0, -floor(Darwin.log10(step) + 1e-9))) ?? 0
        return TickSet(major: ticks.map { roundDecimal($0, places: digits + 2) }, step: step)
    }

    /// Returns nil when the requested spacing cannot be represented or would generate too many ticks.
    public static func stepped(min: Double, max: Double, step: Double) -> [Double]? {
        guard min.isFinite, max.isFinite, max >= min, step.isFinite, step > 0,
            let first = Int(exactly: ceil(min / step - 1e-9)),
            let last = Int(exactly: floor(max / step + 1e-9))
        else { return nil }
        guard first <= last else { return [] }
        let (distance, overflow) = last.subtractingReportingOverflow(first)
        guard !overflow, distance < majorLimit else { return nil }
        var ticks: [Double] = []
        for index in first...last {
            let value = Double(index) * step
            guard value.isFinite, ticks.last.map({ value > $0 }) ?? true else { return nil }
            ticks.append(value)
        }
        return ticks
    }

    public static func niceRange(min: Double, max: Double) -> (Double, Double) {
        guard min.isFinite, max.isFinite, min <= max else { return (0, 1) }
        var lo = min
        var hi = max
        if lo == hi {
            if lo == 0 {
                lo -= 0.5
                hi += 0.5
            } else {
                lo -= abs(lo) * 0.1
                hi += abs(hi) * 0.1
            }
        }
        if !lo.isFinite { lo = min }
        if !hi.isFinite { hi = max }
        if lo == hi { return (lo.nextDown, hi.nextUp) }
        let step = niceStep(raw: (hi - lo) / 5)
        guard step > 0 else { return (lo, hi) }
        let lower = floor(lo / step + 1e-9) * step
        let upper = ceil(hi / step - 1e-9) * step
        guard lower.isFinite, upper.isFinite, lower < upper else { return (lo, hi) }
        let rounded = (roundDecimal(lower, places: 12), roundDecimal(upper, places: 12))
        return rounded.0 < rounded.1 ? rounded : (lower, upper)
    }

    public static func log10(min: Double, max: Double) -> TickSet {
        guard min.isFinite, max.isFinite, min > 0, max > min else {
            return TickSet(major: [], step: 0)
        }
        if Darwin.log10(max / min) < 1 { return linear(min: min, max: max) }
        let lo = Darwin.log10(min)
        let hi = Darwin.log10(max)
        guard let lowPower = Int(exactly: ceil(lo - 1e-12)),
            let highPower = Int(exactly: floor(hi + 1e-12)),
            let minorLow = Int(exactly: floor(lo)),
            let minorHigh = Int(exactly: ceil(hi))
        else { return TickSet(major: [], step: 0) }
        var major: [Double] = []
        var minor: [Double] = []
        if lowPower <= highPower {
            let strideSize = (highPower - lowPower + majorLimit) / majorLimit
            for power in stride(from: lowPower, through: highPower, by: strideSize) {
                let value = pow(10.0, Double(power))
                if value.isFinite, value > 0 { major.append(value) }
            }
        }
        if minorHigh - minorLow < minorLimit / 8 {
            for power in minorLow...minorHigh {
                let decade = pow(10.0, Double(power))
                for factor in 2...9 {
                    let value = decade == 0
                        ? pow(10.0, Double(power) + Darwin.log10(Double(factor)))
                        : Double(factor) * decade
                    if value >= min && value <= max { minor.append(value) }
                }
            }
        }
        return TickSet(major: major, minor: minor, step: 0)
    }

    private static func niceStep(raw: Double) -> Double {
        guard raw > 0, raw.isFinite else { return 0 }
        let power = pow(10.0, floor(Darwin.log10(raw)))
        guard power > 0 else { return raw }
        let fraction = raw / power
        let multiplier: Double
        if fraction < 1.5 { multiplier = 1 }
        else if fraction < 3 { multiplier = 2 }
        else if fraction < 7 { multiplier = 5 }
        else { multiplier = 10 }
        let step = multiplier * power
        return step.isFinite ? step : raw
    }

    private static func roundDecimal(_ value: Double, places: Int) -> Double {
        let scale = pow(10.0, Double(places))
        let scaled = value * scale
        return scaled.isFinite ? scaled.rounded() / scale : value
    }
}

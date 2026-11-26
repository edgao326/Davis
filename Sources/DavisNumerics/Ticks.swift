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
    public static func linear(min: Double, max: Double, target: Int = 5) -> TickSet {
        let step = niceStep(max - min, target: target)
        guard step > 0 else { return TickSet(major: [min], step: 0) }
        let first = Int(ceil(min / step - 1e-9))
        let last = Int(floor(max / step + 1e-9))
        let digits = Swift.max(0, -floor(Darwin.log10(step) + 1e-9))
        var ticks: [Double] = []
        if first <= last {
            for k in first...last {
                ticks.append(roundDecimal(Double(k) * step, places: Int(digits) + 2))
            }
        }
        return TickSet(major: ticks, step: step)
    }

    public static func niceRange(min: Double, max: Double) -> (Double, Double) {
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
        let step = niceStep(hi - lo, target: 5)
        return (
            roundDecimal(floor(lo / step + 1e-9) * step, places: 12),
            roundDecimal(ceil(hi / step - 1e-9) * step, places: 12)
        )
    }

    public static func log10(min: Double, max: Double) -> TickSet {
        guard min > 0, max > min else { return TickSet(major: [], step: 0) }
        if Darwin.log10(max / min) < 1 { return linear(min: min, max: max) }
        let lowPower = Int(ceil(Darwin.log10(min) - 1e-12))
        let highPower = Int(floor(Darwin.log10(max) + 1e-12))
        var major: [Double] = []
        var minor: [Double] = []
        if lowPower <= highPower {
            for power in lowPower...highPower { major.append(pow(10.0, Double(power))) }
        }
        let minorLow = Int(floor(Darwin.log10(min)))
        let minorHigh = Int(ceil(Darwin.log10(max)))
        if minorLow <= minorHigh {
            for power in minorLow...minorHigh {
                let decade = pow(10.0, Double(power))
                for factor in 2...9 {
                    let value = Double(factor) * decade
                    if value >= min && value <= max { minor.append(value) }
                }
            }
        }
        return TickSet(major: major, minor: minor, step: 0)
    }

    private static func niceStep(_ span: Double, target: Int) -> Double {
        guard span > 0, target > 0 else { return 0 }
        let raw = span / Double(target)
        let power = pow(10.0, floor(Darwin.log10(raw)))
        let fraction = raw / power
        let multiplier: Double
        if fraction < 1.5 { multiplier = 1 }
        else if fraction < 3 { multiplier = 2 }
        else if fraction < 7 { multiplier = 5 }
        else { multiplier = 10 }
        return multiplier * power
    }

    private static func roundDecimal(_ value: Double, places: Int) -> Double {
        let scale = pow(10.0, Double(places))
        return (value * scale).rounded() / scale
    }
}

import Foundation

public enum Distributions {
    public static func studentTSurvival(_ t: Double, degreesOfFreedom df: Double) -> Double {
        guard df.isFinite, df > 0, !t.isNaN else { return .nan }
        if t.isInfinite { return t > 0 ? 0 : 1 }
        if df == 1 { return atan2(1, t) / .pi }
        let ratio = abs(t) / sqrt(df)
        let (x, y) = unitFractions(ratio * ratio)
        let half = 0.5 * regularizedBeta(x, y, df / 2, 0.5)
        return t < 0 ? 1 - half : half
    }

    public static func studentTQuantile(_ probability: Double, degreesOfFreedom df: Double) -> Double {
        guard df.isFinite, df > 0, (0...1).contains(probability) else { return .nan }
        if probability == 0.5 { return 0 }
        let positive = probability > 0.5
        let magnitude = positiveStudentTQuantile(positive ? 1 - probability : probability, df: df)
        return positive ? magnitude : -magnitude
    }

    public static func fSurvival(_ f: Double, numeratorDF: Double, denominatorDF: Double) -> Double {
        guard numeratorDF.isFinite, numeratorDF > 0, denominatorDF.isFinite, denominatorDF > 0,
              f >= 0 else { return .nan }
        if f == 0 { return 1 }
        if f.isInfinite { return 0 }
        let (x, y) = unitFractions(f * (numeratorDF / denominatorDF))
        return regularizedBeta(x, y, denominatorDF / 2, numeratorDF / 2)
    }

    public static func chiSquareSurvival(_ chiSquare: Double, degreesOfFreedom df: Double) -> Double {
        guard df.isFinite, df > 0, chiSquare >= 0 else { return .nan }
        let a = df / 2
        let x = chiSquare / 2
        if x == 0 { return 1 }
        if x.isInfinite { return 0 }
        let logScale = a * log(x) - x - lgamma(a)
        if x < a + 1 {
            var term = 1.0
            var sum = term
            for i in 1...iterationLimit {
                term *= x / (a + Double(i))
                sum += term
                if term <= sum * tolerance {
                    return min(1, max(0, -expm1(logScale + log(sum) - log(a))))
                }
            }
        } else {
            var b = x + 1 - a
            var c = 1 / small
            var d = 1 / guarded(b)
            var fraction = d
            for i in 1...iterationLimit {
                let n = Double(i)
                let an = n * (a - n)
                b += 2
                d = 1 / guarded(an * d + b)
                c = guarded(b + an / c)
                let delta = d * c
                fraction *= delta
                if abs(delta - 1) <= tolerance {
                    let logTail = logScale + log(fraction)
                    return logTail.isNaN ? .nan : min(1, exp(logTail))
                }
            }
        }
        return .nan
    }

    static func positiveStudentTQuantile(_ upperTail: Double, df: Double) -> Double {
        if upperTail == 0 { return .infinity }
        if upperTail == 0.5 { return 0 }
        var high = 1.0
        while studentTSurvival(high, degreesOfFreedom: df) > upperTail {
            if high > Double.greatestFiniteMagnitude / 2 { return .infinity }
            high *= 2
        }
        var low = 0.0
        for _ in 0..<64 {
            let mid = low + (high - low) / 2
            let tail = studentTSurvival(mid, degreesOfFreedom: df)
            if !tail.isFinite { return .nan }
            if tail > upperTail { low = mid } else { high = mid }
        }
        return low + (high - low) / 2
    }

    private static let tolerance = 8 * Double.ulpOfOne
    private static let small = Double.leastNormalMagnitude / tolerance
    private static let iterationLimit = 10_000

    private static func guarded(_ value: Double) -> Double {
        abs(value) < small ? (value < 0 ? -small : small) : value
    }

    private static func unitFractions(_ ratio: Double) -> (Double, Double) {
        if ratio <= 1 { return (1 / (1 + ratio), ratio / (1 + ratio)) }
        let inverse = 1 / ratio
        return (inverse / (1 + inverse), 1 / (1 + inverse))
    }

    private static func regularizedBeta(_ x: Double, _ y: Double, _ a: Double, _ b: Double) -> Double {
        if x == 0 { return 0 }
        if y == 0 { return 1 }
        let direct = x < (a + 1) / (a + b + 2)
        let logScale = lgamma(a + b) - lgamma(a) - lgamma(b) + a * log(x) + b * log(y)
        let fraction = direct ? betaFraction(x, a, b) : betaFraction(y, b, a)
        let logTail = logScale + log(fraction) - log(direct ? a : b)
        guard !logTail.isNaN else { return .nan }
        return direct ? min(1, exp(logTail)) : max(0, -expm1(logTail))
    }

    private static func betaFraction(_ x: Double, _ a: Double, _ b: Double) -> Double {
        var c = 1.0
        var d = 1 / guarded(1 - (a + b) * x / (a + 1))
        var fraction = d
        for i in 1...iterationLimit {
            let m = Double(i)
            let even = (m / (a + 2 * m)) * ((b - m) / (a + 2 * m - 1)) * x
            d = 1 / guarded(1 + even * d)
            c = guarded(1 + even / c)
            fraction *= d * c
            let odd = -((a + m) / (a + 2 * m)) * ((a + b + m) / (a + 2 * m + 1)) * x
            d = 1 / guarded(1 + odd * d)
            c = guarded(1 + odd / c)
            let delta = d * c
            fraction *= delta
            if abs(delta - 1) <= tolerance { return fraction }
        }
        return .nan
    }
}

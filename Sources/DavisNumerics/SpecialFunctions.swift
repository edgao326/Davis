import Foundation

public enum SpecialFunctions {
    public static func erfz(_ x: Double) -> Double {
        exp(-x * x / 2) / sqrt(2 * Double.pi)
    }

    public static func erfq(_ x: Double) -> Double {
        0.5 * erfc(x / sqrt(2))
    }

    public static func hazard(_ x: Double) -> Double {
        erfz(x) / erfq(x)
    }

    public static func beta(_ a: Double, _ b: Double) -> Double {
        exp(lgamma(a) + lgamma(b) - lgamma(a + b))
    }

    public static func gammaln(_ x: Double) -> Double {
        lgamma(x)
    }

    public static func w0(_ x: Double) -> Double {
        lambertW(x, branch: 0)
    }

    public static func wm1(_ x: Double) -> Double {
        lambertW(x, branch: -1)
    }

    public static func besselJ(_ order: Int, _ x: Double) -> Double {
        guard let magnitude = Int32(exactly: order.magnitude) else { return .nan }
        let sign = order < 0 && !order.isMultiple(of: 2) ? -1.0 : 1.0
        return sign * jn(magnitude, x)
    }

    public static func besselY(_ order: Int, _ x: Double) -> Double {
        guard let magnitude = Int32(exactly: order.magnitude) else { return .nan }
        let sign = order < 0 && !order.isMultiple(of: 2) ? -1.0 : 1.0
        return sign * yn(magnitude, x)
    }

    public static func besselJnZero(_ n: Int, _ s: Int) -> Double {
        guard n >= 0, n < Int32.max, s > 0 else { return .nan }
        let mu = 4.0 * (Double(n) * Double(n))
        let beta = Double.pi * (Double(s) + Double(n) / 2 - 0.25)
        let inv = 1.0 / (8.0 * beta)
        var x = beta - (mu - 1) * inv
        x -= 4 * (mu - 1) * (7 * mu - 31) / 3 * pow(inv, 3)
        x -= 32 * (mu - 1) * (83 * mu * mu - 982 * mu + 3779) / 15 * pow(inv, 5)

        for _ in 0..<50 {
            let value = besselJ(n, x)
            let derivative = (besselJ(n - 1, x) - besselJ(n + 1, x)) / 2
            if derivative == 0 || !derivative.isFinite { break }
            let next = x - value / derivative
            if abs(next - x) <= 2e-15 * max(1, abs(x)) {
                x = next
                break
            }
            x = next
        }
        return x
    }

    private static func lambertW(_ x: Double, branch: Int) -> Double {
        let minimum = -1.0 / exp(1.0)
        if branch == 0 {
            guard x >= minimum else { return .nan }
        } else {
            guard x >= minimum && x < 0 else { return .nan }
        }
        if x == minimum { return -1 }
        if branch == 0 && x == 0 { return 0 }

        var w: Double
        if branch == -1 {
            let l1 = log(-x)
            let l2 = log(-l1)
            w = l1 - l2 + l2 / l1
        } else if x > 3 {
            let l1 = log(x)
            let l2 = log(l1)
            w = l1 - l2 + l2 / l1
        } else {
            w = log(1 + x)
            if x < -0.25 { w = -0.5 }
        }

        for _ in 0..<100 {
            let ew = exp(w)
            let f = w * ew - x
            let denominator = ew * (w + 1) - (w + 2) * f / (2 * w + 2)
            if denominator == 0 || !denominator.isFinite { break }
            let next = w - f / denominator
            if abs(next - w) <= 2e-15 * max(1, abs(next)) {
                w = next
                break
            }
            w = next
        }
        return w
    }
}

import Foundation

public enum NormalQuantile {
    public static func standard(_ probability: Double) -> Double {
        guard probability > 0, probability < 1 else {
            if probability == 0 { return -.infinity }
            if probability == 1 { return .infinity }
            return .nan
        }
        let tail = min(probability, 1 - probability)
        var lo = 0.0
        var hi = 40.0
        for _ in 0..<54 {
            let mid = (lo + hi) / 2
            if SpecialFunctions.erfq(mid) > tail { lo = mid } else { hi = mid }
        }
        let magnitude = (lo + hi) / 2
        return probability == 0.5 ? 0 : (probability < 0.5 ? -magnitude : magnitude)
    }
}

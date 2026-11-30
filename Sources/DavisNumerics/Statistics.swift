import Foundation

public struct Summary: Equatable {
    public var n: Int
    public var sum: Double
    public var mean: Double
    public var sd: Double
    public var variance: Double
    public var se: Double
    public var min: Double
    public var max: Double
    public var iMin: Int
    public var iMax: Int
    public var median: Double
}

public enum Statistics {
    public static func summary(_ values: [Double]) -> Summary {
        let usable = values.enumerated().filter { !$0.element.isNaN }
        let n = usable.count
        guard n > 0 else {
            return Summary(n: 0, sum: .nan, mean: .nan, sd: .nan, variance: .nan, se: .nan,
                           min: .nan, max: .nan, iMin: -1, iMax: -1, median: .nan)
        }
        let sum = usable.reduce(0.0) { $0 + $1.element }
        let mean = sum / Double(n)
        let variance = n > 1
            ? usable.reduce(0.0) { partial, element in
                let d = element.element - mean
                return partial + d * d
            } / Double(n - 1)
            : 0.0
        let sd = sqrt(variance)
        var minValue = usable[0].element
        var maxValue = usable[0].element
        var iMin = usable[0].offset
        var iMax = usable[0].offset
        for (index, value) in usable {
            if value < minValue { minValue = value; iMin = index }
            if value > maxValue { maxValue = value; iMax = index }
        }
        return Summary(n: n, sum: sum, mean: mean, sd: sd, variance: variance,
                       se: sd / sqrt(Double(n)), min: minValue, max: maxValue,
                       iMin: iMin, iMax: iMax, median: percentile(values, 50))
    }

    public static func percentile(_ values: [Double], _ p: Double) -> Double {
        guard p >= 0, p <= 100 else { return .nan }
        let sorted = values.filter { !$0.isNaN }.sorted()
        guard !sorted.isEmpty else { return .nan }
        if sorted.count == 1 { return sorted[0] }
        let rank = p / 100.0 * Double(sorted.count - 1)
        guard let low = Int(exactly: floor(rank)), let high = Int(exactly: ceil(rank)),
            sorted.indices.contains(low), sorted.indices.contains(high)
        else { return .nan }
        if low == high { return sorted[low] }
        let fraction = rank - Double(low)
        return sorted[low] * (1 - fraction) + sorted[high] * fraction
    }

    public static func histogram(_ values: [Double], begin: Double, end: Double, binSize: Double) -> [Int] {
        guard binSize.isFinite, binSize > 0, begin.isFinite, end.isFinite, end >= begin,
            let count = Int(exactly: ceil((end - begin) / binSize)), (1...1_000_000).contains(count)
        else { return [] }
        var bins = [Int](repeating: 0, count: count)
        for value in values where value >= begin && value <= end && !value.isNaN {
            if let index = Int(exactly: floor((value - begin) / binSize)), index >= 0 {
                bins[min(index, count - 1)] += 1
            }
        }
        return bins
    }

    public static func automaticBins(_ values: [Double]) -> (begin: Double, end: Double, binSize: Double) {
        let usable = values.filter { $0.isFinite }
        guard let minValue = usable.min(), let maxValue = usable.max(), maxValue > minValue else {
            return (0, 1, 0.1)
        }
        let n = Double(usable.count)
        let q1 = percentile(usable, 25)
        let q3 = percentile(usable, 75)
        let iqr = q3 - q1
        let range = maxValue - minValue
        let count: Int
        if iqr == 0 {
            count = 10
        } else {
            let width = 2 * iqr * pow(n, -1.0 / 3.0)
            count = Int(exactly: min(100, max(5, ceil(range / width)))) ?? 10
        }
        return (minValue, maxValue, range / Double(count))
    }
}

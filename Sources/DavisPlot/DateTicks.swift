import Foundation

/// Calendar-aligned UTC tick generator for date axes (part-3 M1).
public enum DateTicks {
    private static let timestampLimit = 1e12

    public struct Result: Equatable {
        public var major: [Double]
        public var pattern: String
    }

    private enum StepUnit {
        case second(Int)
        case minute(Int)
        case hour(Int)
        case day(Int)
        case month(Int)
        case year(Int)

        var approxSeconds: Double {
            switch self {
            case .second(let n): return Double(n)
            case .minute(let n): return Double(n) * 60
            case .hour(let n): return Double(n) * 3600
            case .day(let n): return Double(n) * 86400
            case .month(let n): return Double(n) * 86400 * 30.4375
            case .year(let n): return Double(n) * 86400 * 365.25
            }
        }
    }

    private static let candidates: [StepUnit] = [
        .second(1), .second(2), .second(5), .second(10), .second(15), .second(30),
        .minute(1), .minute(2), .minute(5), .minute(10), .minute(15), .minute(30),
        .hour(1), .hour(2), .hour(3), .hour(6), .hour(12),
        .day(1), .day(2), .day(7), .day(14),
        .month(1), .month(2), .month(3), .month(6),
        .year(1), .year(2), .year(5), .year(10), .year(20), .year(50), .year(100),
    ]

    public static func generate(min: Double, max: Double, maxTicks: Int = 7) -> Result {
        guard abs(min) <= timestampLimit, abs(max) <= timestampLimit, maxTicks > 0 else {
            return Result(major: [], pattern: "yyyy-MM-dd")
        }
        guard max > min else {
            return Result(major: [min], pattern: "yyyy-MM-dd")
        }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current

        let span = max - min
        let startDate = Date(timeIntervalSince1970: min)
        let endDate = Date(timeIntervalSince1970: max)
        let spansMultipleYears =
            cal.component(.year, from: startDate) != cal.component(.year, from: endDate)

        for unit in candidates {
            if span / unit.approxSeconds > Double(maxTicks) * 2.2 { continue }
            let ticks = buildTicks(unit: unit, min: min, max: max, cal: cal)
            if ticks.count <= maxTicks {
                return Result(
                    major: ticks,
                    pattern: pattern(for: unit, multiYear: spansMultipleYears))
            }
        }
        let fallback = buildTicks(unit: .year(100), min: min, max: max, cal: cal)
        return Result(major: Array(fallback.prefix(maxTicks)), pattern: "yyyy")
    }

    public static func format(_ timestamp: Double, pattern: String) -> String {
        guard abs(timestamp) <= timestampLimit else { return "" }
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = pattern
        return formatter.string(from: Date(timeIntervalSince1970: timestamp))
    }

    private static func pattern(for unit: StepUnit, multiYear: Bool) -> String {
        switch unit {
        case .second: return "HH:mm:ss"
        case .minute, .hour: return "HH:mm"
        case .day: return "d MMM"
        case .month: return multiYear ? "MMM yyyy" : "MMM"
        case .year: return "yyyy"
        }
    }

    private static func buildTicks(
        unit: StepUnit, min: Double, max: Double, cal: Calendar
    ) -> [Double] {
        switch unit {
        case .second(let n):
            return fixedStep(Double(n), min: min, max: max)
        case .minute(let n):
            return fixedStep(Double(n) * 60, min: min, max: max)
        case .hour(let n):
            return fixedStep(Double(n) * 3600, min: min, max: max)
        case .day(let n):
            return fixedStep(Double(n) * 86400, min: min, max: max)
        case .month(let n):
            return monthTicks(step: n, min: min, max: max, cal: cal)
        case .year(let n):
            return yearTicks(step: n, min: min, max: max, cal: cal)
        }
    }

    private static func fixedStep(_ step: Double, min: Double, max: Double) -> [Double] {
        let first = ceil(min / step - 1e-9) * step
        var result: [Double] = []
        var v = first
        while v <= max + 1e-9, result.count < 50 {
            result.append(v)
            v += step
        }
        return result
    }

    private static func monthTicks(
        step: Int, min: Double, max: Double, cal: Calendar
    ) -> [Double] {
        let start = Date(timeIntervalSince1970: min)
        var year = cal.component(.year, from: start)
        var month = ((cal.component(.month, from: start) - 1) / step) * step + 1
        var result: [Double] = []
        for _ in 0..<51 where result.count < 50 {
            var comps = DateComponents()
            comps.year = year
            comps.month = month
            comps.day = 1
            guard let date = cal.date(from: comps) else { break }
            let ts = date.timeIntervalSince1970
            if ts > max + 1e-9 { break }
            if ts >= min - 1e-9 { result.append(ts) }
            month += step
            while month > 12 {
                month -= 12
                year += 1
            }
        }
        return result
    }

    private static func yearTicks(
        step: Int, min: Double, max: Double, cal: Calendar
    ) -> [Double] {
        let start = Date(timeIntervalSince1970: min)
        let startYear = cal.component(.year, from: start)
        let remainder = startYear % step
        var year = startYear - remainder - (remainder < 0 ? step : 0)
        var result: [Double] = []
        for _ in 0..<51 where result.count < 50 {
            var comps = DateComponents()
            comps.year = year
            comps.month = 1
            comps.day = 1
            guard let date = cal.date(from: comps) else { break }
            let ts = date.timeIntervalSince1970
            if ts > max + 1e-9 { break }
            if ts >= min - 1e-9 { result.append(ts) }
            year += step
        }
        return result
    }
}

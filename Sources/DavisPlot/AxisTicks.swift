import CoreGraphics
import DavisCore
import DavisNumerics
import Foundation

/// Resolved tick positions, formatted label blocks, and optional scale suffix for an axis.
public struct ResolvedAxisTicks: Equatable {
    public var major: [Double]
    public var minor: [Double]
    public var labels: [TextBlock]
    /// Markup suffix appended to the axis title when automatic scientific factoring triggers,
    /// e.g. `"(×10^{-5})"`.
    public var titleSuffix: String?

    public init(
        major: [Double], minor: [Double], labels: [TextBlock], titleSuffix: String? = nil
    ) {
        self.major = major
        self.minor = minor
        self.labels = labels
        self.titleSuffix = titleSuffix
    }

    func labelsThatFit(
        map: ScaleMap, horizontal: Bool, alignment: TextAlignment, angle: Double,
        include: (Double) -> Bool = { _ in true }
    ) -> [(coordinate: CGFloat, block: TextBlock)] {
        let candidates = zip(major, labels).compactMap { value, block
            -> (coordinate: CGFloat, block: TextBlock, low: CGFloat, high: CGFloat)? in
            guard include(value), !block.isEmpty, let coordinate = map.toPlot(value), angle.isFinite else { return nil }
            let anchor = horizontal ? CGPoint(x: coordinate, y: 0) : CGPoint(x: 0, y: coordinate)
            let box = TextMeasurer.boundingBox(block, anchor: anchor, alignment: alignment, angle: angle)
            return (coordinate, block, horizontal ? box.minX : box.minY, horizontal ? box.maxX : box.maxY)
        }
        guard let first = candidates.first, let last = candidates.last else { return [] }
        let increasing = first.coordinate <= last.coordinate
        for step in 1...candidates.count {
            var low = first.low
            var high = first.high
            var kept = [(first.coordinate, first.block)]
            for index in stride(from: step, to: candidates.count, by: step) {
                let candidate = candidates[index]
                guard increasing ? candidate.low >= high : candidate.high <= low else { break }
                kept.append((candidate.coordinate, candidate.block))
                low = candidate.low
                high = candidate.high
            }
            if kept.count == (candidates.count - 1) / step + 1 { return kept }
        }
        return []
    }
}

/// Computes major/minor ticks and formats tick labels per part-3 M1 and UI §9.
public enum AxisTicks {
    private static let minorLimit = 2_000
    private static let minus = "\u{2212}"
    private static let months = [
        "Jan", "Feb", "Mar", "Apr", "May", "Jun",
        "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
    ]
    private static let weekdays = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    public static func resolve(
        axis: Axis, min: Double, max: Double,
        fontSize: Double, fontFamily: String, data: DataProvider? = nil,
        allowsOffset: Bool = true
    ) -> ResolvedAxisTicks {
        guard min.isFinite, max.isFinite, max > min else {
            return ResolvedAxisTicks(major: [], minor: [], labels: [])
        }

        if case .date(let customPattern) = axis.labelFormat, axis.scale == .linear {
            let dt = DateTicks.generate(min: min, max: max)
            let pat = customPattern.isEmpty ? dt.pattern : customPattern
            let labels = dt.major.map {
                LabelMarkup.parse(
                    DateTicks.format($0, pattern: pat),
                    font: axis.tickFont, fontSize: fontSize, fontFamily: fontFamily, color: axis.color)
            }
            return ResolvedAxisTicks(major: dt.major, minor: [], labels: labels)
        }

        let major: [Double]
        let minor: [Double]
        let step: Double

        switch axis.scale {
        case .log10:
            let set = Ticks.log10(min: min, max: max)
            major = set.major
            minor = set.minor
            step = set.step
        case .linear:
            if let explicit = axis.majorStep,
                let ticks = Ticks.stepped(min: min, max: max, step: explicit),
                ticks.isEmpty || (axis.minorCount ?? automaticMinorCount(for: explicit))
                    <= minorLimit / (ticks.count + 1)
            {
                step = explicit
                major = ticks
            } else {
                let set = Ticks.linear(min: min, max: max, target: 5)
                major = set.major
                step = set.step
            }
            let minorCount = axis.minorCount ?? automaticMinorCount(for: step)
            minor = linearMinorTicks(min: min, max: max, major: major, step: step, count: minorCount)
        }

        let (labels, suffix) = formatLabels(
            major: major, step: step, axis: axis,
            fontSize: fontSize, fontFamily: fontFamily, data: data, allowsOffset: allowsOffset)
        return ResolvedAxisTicks(major: major, minor: minor, labels: labels, titleSuffix: suffix)
    }

    /// Automatic minor count: 4 when the step mantissa is 1 or 5, 1 when it is 2 (M1 spec).
    public static func automaticMinorCount(for step: Double) -> Int {
        guard step > 0, step.isFinite else { return 0 }
        let exp = floor(log10(step) + 1e-9)
        let mantissa = step / pow(10.0, exp)
        if abs(mantissa - 2.0) < 0.3 { return 1 }
        return 4
    }

    private static func linearMinorTicks(
        min: Double, max: Double, major: [Double], step: Double, count: Int
    ) -> [Double] {
        guard step > 0, let firstMajor = major.first else { return [] }
        let count = Swift.min(count, minorLimit / (major.count + 1))
        guard count > 0 else { return [] }
        let sub = step / Double(count + 1)
        guard sub > 0 else { return [] }
        let tolerance = Swift.min(1e-12, step * 1e-9)
        var result: [Double] = []
        var base = firstMajor - step
        for _ in 0...major.count {
            let next = base + step
            for k in 1...count {
                let v = base + Double(k) * sub
                if v > min + tolerance, v < max - tolerance, v > base, v < next,
                    result.last.map({ v > $0 }) ?? true
                {
                    result.append(v)
                }
            }
            if !base.isFinite { base = firstMajor }
            else if next > base { base = next }
            else { break }
        }
        return result
    }

    private static func formatLabels(
        major: [Double], step: Double, axis: Axis,
        fontSize: Double, fontFamily: String, data: DataProvider?, allowsOffset: Bool
    ) -> ([TextBlock], String?) {
        func block(_ markup: String) -> TextBlock {
            LabelMarkup.parse(
                markup, font: axis.tickFont, fontSize: fontSize, fontFamily: fontFamily, color: axis.color)
        }

        switch axis.labelFormat {
        case .automatic:
            if axis.scale == .log10, step == 0 {
                let labels = major.map { v -> TextBlock in
                    guard let exp = Int(exactly: round(log10(v))) else { return block("") }
                    return block("10^{\(signedInt(exp))}")
                }
                return (labels, nil)
            }
            if allowsOffset, let offset = offsetLabels(major, step: step) {
                return (offset.labels.map(block), offset.suffix)
            }
            let largest = major.map { abs($0) }.max() ?? 0
            if largest > 0 && (largest >= 1e6 || largest < 1e-3) {
                guard let exp = Int(exactly: floor(log10(largest) + 1e-12)) else {
                    return (major.map { block(String($0)) }, nil)
                }
                let scale = max(Double.leastNonzeroMagnitude, pow(10.0, Double(exp)))
                let scaledStep = step / scale
                let dec = decimals(for: scaledStep)
                let labels = major.map { v in
                    block(formatShortest(v / scale, maxDecimals: dec))
                }
                return (labels, "(×10^{\(signedInt(exp))})")
            }
            let dec = decimals(for: step)
            let labels = major.map { v in block(formatShortest(v, maxDecimals: dec)) }
            return (labels, nil)

        case .decimal(let n):
            let places = min(324, max(0, n))
            let labels = major.map { v in block(formatFixed(v, decimals: places)) }
            return (labels, nil)

        case .scientific(let n):
            let places = min(324, max(0, n))
            let labels = major.map { v in block(formatScientific(v, decimals: places)) }
            return (labels, nil)

        case .date(let pattern):
            let pat = pattern.isEmpty ? "yyyy-MM-dd" : pattern
            return (major.map { block(DateTicks.format($0, pattern: pat)) }, nil)

        case .month:
            let labels = major.map { v -> TextBlock in
                return block(months[wrappedIndex(v, count: months.count)])
            }
            return (labels, nil)

        case .weekday:
            let labels = major.map { v -> TextBlock in
                return block(weekdays[wrappedIndex(v, count: weekdays.count)])
            }
            return (labels, nil)

        case .text(let tableID, let columnID):
            let col = data?.table(tableID)?.columns.first(where: { $0.id == columnID })
            let labels = major.map { v -> TextBlock in
                guard let row = Int(exactly: round(v)), let col, row >= 0 else { return block("") }
                switch col.values {
                case .text(let arr) where row < arr.count:
                    return block(arr[row])
                case .number(let arr) where row < arr.count && !arr[row].isNaN:
                    return block(formatShortest(arr[row], maxDecimals: 6))
                default:
                    return block("")
                }
            }
            return (labels, nil)
        }
    }

    private static func offsetLabels(_ major: [Double], step: Double) -> (labels: [String], suffix: String)? {
        guard let origin = major.first, let last = major.last else { return nil }
        let span = last - origin
        guard span > 0, span < abs(origin) * 1e-8,
            let exp = Int(exactly: floor(log10(span)))
        else { return nil }
        let scale = pow(10.0, Double(exp))
        guard scale > 0 else { return nil }
        let offsets = major.map { ($0 - origin) / scale }
        let places = decimals(for: (step > 0 ? step : span) / scale)
        let rounded = offsets.map { formatShortest($0, maxDecimals: places) }
        let labels = Set(rounded).count == rounded.count ? rounded : offsets.map { String($0) }
        let sign = origin < 0 ? minus : "+"
        let magnitude = String(abs(origin)).replacingOccurrences(of: "-", with: minus)
        let intercept = magnitude.hasSuffix(".0") ? String(magnitude.dropLast(2)) : magnitude
        return (labels, "(×10^{\(signedInt(exp))} \(sign) \(intercept))")
    }

    private static func wrappedIndex(_ value: Double, count: Int) -> Int {
        let remainder = Int(exactly: value.rounded().truncatingRemainder(dividingBy: Double(count))) ?? 0
        return (remainder - 1 + 2 * count) % count
    }

    private static func decimals(for step: Double) -> Int {
        guard step > 0, step.isFinite else { return 0 }
        return Int(exactly: max(0, -floor(log10(step) + 1e-9))) ?? 0
    }

    private static func formatFixed(_ value: Double, decimals: Int) -> String {
        let clean = abs(value) < 1e-12 ? 0.0 : value
        let neg = clean < 0
        let formatted = String(format: "%.\(decimals)f", abs(clean))
        return neg ? "\(minus)\(formatted)" : formatted
    }

    private static func formatShortest(_ value: Double, maxDecimals: Int) -> String {
        let clean = abs(value) < 1e-12 ? 0.0 : value
        let neg = clean < 0
        var text = String(format: "%.\(max(0, maxDecimals))f", abs(clean))
        if text.contains(".") {
            while text.last == "0" { text.removeLast() }
            if text.last == "." { text.removeLast() }
        }
        if text == "0" { return "0" }
        return neg ? "\(minus)\(text)" : text
    }

    private static func formatScientific(_ value: Double, decimals: Int) -> String {
        if abs(value) < 1e-15 { return "0" }
        let neg = value < 0
        let a = abs(value)
        guard let exp = Int(exactly: floor(log10(a))) else { return String(value) }
        let mantissa = a / pow(10.0, Double(exp))
        let mText = String(format: "%.\(decimals)f", mantissa)
        let sign = neg ? minus : ""
        return "\(sign)\(mText) × 10^{\(signedInt(exp))}"
    }

    private static func signedInt(_ n: Int) -> String {
        n < 0 ? "\(minus)\(-n)" : "\(n)"
    }
}

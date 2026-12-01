import Foundation

public enum InferenceError: Error, Equatable {
    case mismatchedRows
    case nonFiniteInput
    case insufficientData
    case zeroVariance
    case invalidConfidenceLevel
    case tooManyCells
    case numericalOverflow
}

public enum TestAlternative: Equatable {
    case twoSided
    case less
    case greater
}

public struct ConfidenceInterval: Equatable {
    public let level: Double
    public let lower: Double?
    public let upper: Double?
}

public struct TTestResult: Equatable {
    public let estimate: Double
    public let interval: ConfidenceInterval
    public let statistic: Double
    public let degreesOfFreedom: Double
    public let pValue: Double
    public let standardizedEffect: Double
    public let sampleSizes: [Int]
}

public struct InferenceGroup: Equatable {
    public let label: String
    public let count: Int
    public let mean: Double
    public let sampleSD: Double?
    public let minimum: Double
    public let firstQuartile: Double
    public let median: Double
    public let thirdQuartile: Double
    public let maximum: Double
}

public struct OneWayANOVAResult: Equatable {
    public let groups: [InferenceGroup]
    public let statistic: Double
    public let numeratorDF: Int
    public let denominatorDF: Int
    public let pValue: Double
    public let etaSquared: Double
}

/// Calculations on finite samples. Row selection and exclusions are the caller's responsibility.
public enum Inference {
    public static func oneSampleT(
        _ values: [Double], nullMean: Double = 0, confidence: Double = 0.95,
        alternative: TestAlternative = .twoSided
    ) throws -> TTestResult {
        guard values.count >= 2 else { throw InferenceError.insufficientData }
        guard nullMean.isFinite else { throw InferenceError.nonFiniteInput }
        let sample = try SampleMoments(values)
        let contrast = sample.meanDifference(from: nullMean)
        let n = Double(values.count)
        guard sample.sd > 0 else { throw InferenceError.zeroVariance }
        return try tResult(
            estimate: sample.mean, contrast: contrast, standardError: sample.sd / sqrt(n),
            df: n - 1, effect: contrast / sample.sd, counts: [values.count],
            confidence: confidence, alternative: alternative
        )
    }

    public static func pairedT(
        _ first: [Double], _ second: [Double], confidence: Double = 0.95,
        alternative: TestAlternative = .twoSided
    ) throws -> TTestResult {
        guard first.count == second.count else { throw InferenceError.mismatchedRows }
        guard first.allSatisfy(\.isFinite), second.allSatisfy(\.isFinite) else {
            throw InferenceError.nonFiniteInput
        }
        let differences = zip(first, second).map { $0 - $1 }
        guard differences.allSatisfy(\.isFinite) else { throw InferenceError.numericalOverflow }
        return try oneSampleT(differences, confidence: confidence, alternative: alternative)
    }

    public static func welchT(
        _ first: [Double], _ second: [Double], confidence: Double = 0.95,
        alternative: TestAlternative = .twoSided
    ) throws -> TTestResult {
        guard first.count >= 2, second.count >= 2 else { throw InferenceError.insufficientData }
        let a = try SampleMoments(first), b = try SampleMoments(second)
        let n = Double(first.count), m = Double(second.count)
        let contrast = a.meanDifference(from: b)
        let seA = a.sd / sqrt(n), seB = b.sd / sqrt(m)
        guard a.sd > 0 || b.sd > 0 else { throw InferenceError.zeroVariance }
        let standardError = hypot(seA, seB)
        let weightA = pow(seA / standardError, 2), weightB = pow(seB / standardError, 2)
        let df = 1 / (pow(weightA, 2) / (n - 1) + pow(weightB, 2) / (m - 1))
        let pooledSD = hypot(a.sd * sqrt((n - 1) / (n + m - 2)), b.sd * sqrt((m - 1) / (n + m - 2)))
        return try tResult(
            estimate: contrast, contrast: contrast, standardError: standardError, df: df,
            effect: contrast / pooledSD, counts: [first.count, second.count],
            confidence: confidence, alternative: alternative
        )
    }

    public static func groupedSummary(_ values: [Double], groups: [String]) throws -> [InferenceGroup] {
        try partition(values, groups: groups).map { try describe($0.values, label: $0.label) }
    }

    public static func oneWayANOVA(_ values: [Double], groups: [String]) throws -> OneWayANOVAResult {
        let grouped = try partition(values, groups: groups)
        let numeratorDF = grouped.count - 1
        let denominatorDF = values.count - grouped.count
        guard numeratorDF > 0, denominatorDF > 0 else { throw InferenceError.insufficientData }
        let scale = SampleScale(values)
        let grandMean = values.reduce(0) { $0 + scale.normalize($1) } / Double(values.count)
        var between = 0.0, within = 0.0
        var summaries: [InferenceGroup] = []
        for group in grouped {
            let sample = try SampleMoments(group.values)
            let n = Double(group.values.count)
            let mean = scale.normalize(sample.origin) + sample.offset / scale.span
            between += n * pow(mean - grandMean, 2)
            within += (n - 1) * pow(sample.sd / scale.span, 2)
            summaries.append(describe(group.values, label: group.label, sample: sample))
        }
        guard within > 0 else { throw InferenceError.zeroVariance }
        let f = (between / Double(numeratorDF)) / (within / Double(denominatorDF))
        let p = Distributions.fSurvival(f, numeratorDF: Double(numeratorDF), denominatorDF: Double(denominatorDF))
        guard f.isFinite, p.isFinite else { throw InferenceError.numericalOverflow }
        return OneWayANOVAResult(
            groups: summaries, statistic: f, numeratorDF: numeratorDF, denominatorDF: denominatorDF,
            pValue: p, etaSquared: between / (between + within)
        )
    }

    private static func tResult(
        estimate: Double, contrast: Double, standardError: Double, df: Double, effect: Double,
        counts: [Int], confidence: Double, alternative: TestAlternative
    ) throws -> TTestResult {
        guard confidence > 0, confidence < 1 else { throw InferenceError.invalidConfidenceLevel }
        let t = contrast / standardError
        guard estimate.isFinite, t.isFinite, df.isFinite, effect.isFinite else {
            throw InferenceError.numericalOverflow
        }
        let p: Double
        let critical: Double
        if alternative == .twoSided {
            p = 2 * Distributions.studentTSurvival(abs(t), degreesOfFreedom: df)
            critical = Distributions.positiveStudentTQuantile((1 - confidence) / 2, df: df)
        } else {
            p = Distributions.studentTSurvival(alternative == .less ? -t : t, degreesOfFreedom: df)
            critical = confidence < 0.5
                ? -Distributions.positiveStudentTQuantile(confidence, df: df)
                : Distributions.positiveStudentTQuantile(1 - confidence, df: df)
        }
        let width = critical * standardError
        let lower: Double? = alternative == .less ? nil : estimate - width
        let upper: Double? = alternative == .greater ? nil : estimate + width
        guard p.isFinite, (lower?.isFinite ?? true), (upper?.isFinite ?? true) else {
            throw InferenceError.numericalOverflow
        }
        return TTestResult(
            estimate: estimate, interval: ConfidenceInterval(level: confidence, lower: lower, upper: upper),
            statistic: t, degreesOfFreedom: df, pValue: p, standardizedEffect: effect, sampleSizes: counts
        )
    }

    private static func partition(
        _ values: [Double], groups: [String]
    ) throws -> [(label: String, values: [Double])] {
        guard values.count == groups.count else { throw InferenceError.mismatchedRows }
        guard !values.isEmpty else { throw InferenceError.insufficientData }
        guard values.allSatisfy(\.isFinite) else { throw InferenceError.nonFiniteInput }
        var indices: [String: Int] = [:]
        var grouped: [(label: String, values: [Double])] = []
        for (label, value) in zip(groups, values) {
            if let index = indices[label] {
                grouped[index].values.append(value)
            } else {
                indices[label] = grouped.count
                grouped.append((label, [value]))
            }
        }
        return grouped
    }

    private static func describe(_ values: [Double], label: String) throws -> InferenceGroup {
        describe(values, label: label, sample: try SampleMoments(values))
    }

    private static func describe(_ values: [Double], label: String, sample: SampleMoments) -> InferenceGroup {
        let q = Statistics.quartiles(values)
        return InferenceGroup(
            label: label, count: values.count, mean: sample.mean, sampleSD: values.count > 1 ? sample.sd : nil,
            minimum: q.min, firstQuartile: q.q1, median: q.median, thirdQuartile: q.q3, maximum: q.max
        )
    }
}

private struct SampleScale {
    let origin: Double
    let span: Double

    init(_ values: [Double]) {
        let first = values[0]
        let range = values.reduce(0) { max($0, abs($1 - first)) }
        origin = range.isFinite ? first : 0
        span = range.isFinite ? (range == 0 ? 1 : range) : values.reduce(0) { max($0, abs($1)) }
    }

    func normalize(_ value: Double) -> Double { (value - origin) / span }
}

private struct SampleMoments {
    let origin: Double
    let offset: Double
    let mean: Double
    let sd: Double

    init(_ values: [Double]) throws {
        guard !values.isEmpty else { throw InferenceError.insufficientData }
        guard values.allSatisfy(\.isFinite) else { throw InferenceError.nonFiniteInput }
        let scale = SampleScale(values)
        let centered = values.map(scale.normalize)
        let average = centered.reduce(0, +) / Double(values.count)
        let squared = centered.reduce(0) { $0 + pow($1 - average, 2) }
        origin = scale.origin
        offset = average * scale.span
        mean = origin + offset
        sd = values.count < 2 ? 0 : sqrt(squared / Double(values.count - 1)) * scale.span
        guard mean.isFinite, sd.isFinite else { throw InferenceError.numericalOverflow }
    }

    func meanDifference(from reference: Double) -> Double {
        let delta = origin - reference
        return delta.isFinite ? delta + offset : mean - reference
    }

    func meanDifference(from other: SampleMoments) -> Double {
        let delta = origin - other.origin
        let offsetDelta = offset - other.offset
        return delta.isFinite && offsetDelta.isFinite ? delta + offsetDelta : mean - other.mean
    }
}

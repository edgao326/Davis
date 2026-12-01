import Foundation

public struct ChiSquareIndependenceResult: Equatable {
    public let rowLabels: [String]
    public let columnLabels: [String]
    public let observed: [[Int]]
    public let expected: [[Double]]
    public let sampleSize: Int
    public let statistic: Double
    public let degreesOfFreedom: Int
    public let pValue: Double
    public let cramersV: Double
    public let expectedBelowOne: Int
    public let expectedBelowFive: Int

    public var hasSparseExpectedCounts: Bool {
        expectedBelowOne > 0 || expectedBelowFive > rowLabels.count * columnLabels.count / 5
    }
}

extension Inference {
    /// Pearson's chi-square test without a continuity correction.
    public static func chiSquareIndependence(
        _ rowCategories: [String], _ columnCategories: [String]
    ) throws -> ChiSquareIndependenceResult {
        guard rowCategories.count == columnCategories.count else { throw InferenceError.mismatchedRows }
        let rows = CategoryIndex(rowCategories)
        let columns = CategoryIndex(columnCategories)
        let rowCount = rows.labels.count, columnCount = columns.labels.count
        guard rowCount >= 2, columnCount >= 2 else { throw InferenceError.insufficientData }
        guard rowCount <= 1_000_000 / columnCount else { throw InferenceError.tooManyCells }

        var observed = Array(repeating: Array(repeating: 0, count: columnCount), count: rowCount)
        var rowTotals = Array(repeating: 0, count: rowCount)
        var columnTotals = Array(repeating: 0, count: columnCount)
        for (r, c) in zip(rows.indices, columns.indices) {
            observed[r][c] += 1
            rowTotals[r] += 1
            columnTotals[c] += 1
        }
        let n = Double(rowCategories.count)
        var expected: [[Double]] = []
        var statistic = 0.0
        var belowOne = 0, belowFive = 0
        for (r, total) in rowTotals.enumerated() {
            let counts = columnTotals.map { Double(total) * Double($0) / n }
            expected.append(counts)
            for (o, e) in zip(observed[r], counts) {
                statistic += pow(Double(o) - e, 2) / e
                if e < 1 { belowOne += 1 }
                if e < 5 { belowFive += 1 }
            }
        }
        let df = (rowCount - 1) * (columnCount - 1)
        let p = Distributions.chiSquareSurvival(statistic, degreesOfFreedom: Double(df))
        guard p.isFinite else { throw InferenceError.numericalOverflow }
        return ChiSquareIndependenceResult(
            rowLabels: rows.labels, columnLabels: columns.labels, observed: observed, expected: expected,
            sampleSize: rowCategories.count, statistic: statistic, degreesOfFreedom: df, pValue: p,
            cramersV: sqrt(statistic / (n * Double(min(rowCount, columnCount) - 1))),
            expectedBelowOne: belowOne, expectedBelowFive: belowFive
        )
    }
}

private struct CategoryIndex {
    var labels: [String] = []
    var indices: [Int] = []

    init(_ data: [String]) {
        var lookup: [String: Int] = [:]
        for category in data {
            if let index = lookup[category] {
                indices.append(index)
            } else {
                lookup[category] = labels.count
                indices.append(labels.count)
                labels.append(category)
            }
        }
    }
}

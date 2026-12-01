import DavisNumerics
import Testing

// References: Python 3 stdlib statistics.mean/variance and the textbook t, Welch–Satterthwaite,
// and sums-of-squares formulas. For t tails, substitute t = sqrt(df) * tan(theta) in the density
// and integrate cos(theta)^(df - 1) from atan(t/sqrt(df)) to pi/2 (8192-panel Simpson quadrature,
// multiplied by Gamma((df+1)/2)/(sqrt(pi)*Gamma(df/2))); bisect those integrals for CI cutoffs.
// F(2, d) has survival (1 + 2*f/d)^(-d/2); chi-square(2) has survival exp(-x/2).
// Effects use sample SD (one-sample), SD of paired differences, pooled sample SD (Welch), or
// SS_between/SS_total (ANOVA), respectively.
@Test func oneSampleTAgainstIndependentReference() throws {
    let values: [Double] = [9, 10, 12, 13, 15]
    let result = try Inference.oneSampleT(values, nullMean: 10)
    #expect(result.sampleSizes == [5])
    #expect(abs(result.estimate - 11.8) < 1e-12)
    #expect(result.degreesOfFreedom == 4)
    #expect(abs(result.statistic - 1.6858544608470498) < 1e-11)
    #expect(abs(result.pValue - 0.167103315732598) < 1e-11)
    #expect(abs(result.standardizedEffect - 0.7539370349250523) < 1e-11)
    try checkInterval(result.interval, lower: 8.835567834933384, upper: 14.764432165066617)

    let greater = try Inference.oneSampleT(values, nullMean: 10, alternative: .greater)
    #expect(abs(greater.pValue - 0.08355165786629896) < 1e-11)
    #expect(abs((try #require(greater.interval.lower)) - 9.52381050410489) < 1e-10)
    #expect(greater.interval.upper == nil)
    let less = try Inference.oneSampleT(values, nullMean: 10, alternative: .less)
    #expect(abs(less.pValue - 0.916448342133701) < 1e-11)
    #expect(less.interval.lower == nil)
    #expect(abs((try #require(less.interval.upper)) - 14.07618949589511) < 1e-10)

    let medianBound = try Inference.oneSampleT(values, confidence: 0.5, alternative: .greater)
    #expect(medianBound.interval.lower == medianBound.estimate)
}

@Test func pairedTUsesSuppliedRowOrderAndDifferenceStandardDeviation() throws {
    let first: [Double] = [11, 14, 17, 16, 22]
    let second: [Double] = [10, 11, 15, 15, 17]
    let result = try Inference.pairedT(first, second)
    #expect(result.sampleSizes == [5])
    #expect(abs(result.estimate - 2.4) < 1e-12)
    #expect(result.degreesOfFreedom == 4)
    #expect(abs(result.statistic - 3.2071349029490928) < 1e-11)
    #expect(abs(result.pValue - 0.03267792333680302) < 1e-11)
    #expect(abs(result.standardizedEffect - 1.4342743312012722) < 1e-11)
    try checkInterval(result.interval, lower: 0.32229873263286324, upper: 4.477701267367136)

    let reversed = try Inference.pairedT(second, first)
    #expect(reversed.estimate == -result.estimate)
    #expect(reversed.statistic == -result.statistic)
    #expect(reversed.pValue == result.pValue)
}

@Test func welchTUsesSeparateVarianceAndFractionalDegreesOfFreedom() throws {
    let result = try Inference.welchT([9, 10, 12, 13, 15], [4, 9, 10, 11, 19, 24])
    #expect(result.sampleSizes == [5, 6])
    #expect(abs(result.estimate + 1.0333333333333332) < 1e-12)
    #expect(abs(result.degreesOfFreedom - 6.235788360946954) < 1e-11)
    #expect(abs(result.statistic + 0.3262073729062728) < 1e-11)
    #expect(abs(result.pValue - 0.7549385041124935) < 1e-11)
    #expect(abs(result.standardizedEffect + 0.1821534589575416) < 1e-11)
    try checkInterval(result.interval, lower: -8.71396912098752, upper: 6.647302454320853)
    let oneConstant = try Inference.welchT([2, 2, 2], [1, 2, 3, 4])
    #expect(abs(oneConstant.degreesOfFreedom - 3) < 1e-12)
}

@Test func groupedSummaryPreservesFirstAppearanceAndOmitsSingletonSD() throws {
    let groups = try Inference.groupedSummary([4, 9, 1, 7, 2], groups: ["Z", "B", "A", "Z", "Z"])
    #expect(groups.map(\.label) == ["Z", "B", "A"])
    #expect(groups.map(\.count) == [3, 1, 1])
    #expect(abs(groups[0].mean - 13.0 / 3) < 1e-12)
    #expect(abs((try #require(groups[0].sampleSD)) - 19.0.squareRoot() / 3.0.squareRoot()) < 1e-12)
    #expect(groups[0].minimum == 2)
    #expect(groups[0].firstQuartile == 3)
    #expect(groups[0].median == 4)
    #expect(groups[0].thirdQuartile == 5.5)
    #expect(groups[0].maximum == 7)
    #expect(groups[1].sampleSD == nil)
}

@Test func oneWayANOVAReportsOmnibusOnlyForUnequalGroupSizes() throws {
    let values: [Double] = [3, 6, 2, 4, 7, 3, 5, 8, 5, 10, 6, 7]
    let labels = ["Z", "A", "M", "Z", "A", "M", "Z", "A", "M", "A", "M", "M"]
    let result = try Inference.oneWayANOVA(values, groups: labels)
    #expect(result.groups.map(\.label) == ["Z", "A", "M"])
    #expect(result.groups.map(\.count) == [3, 4, 5])
    #expect(result.numeratorDF == 2)
    #expect(result.denominatorDF == 9)
    #expect(abs(result.statistic - 4.999105545617174) < 1e-11)
    #expect(abs(result.pValue - 0.03466443313540988) < 1e-11)
    #expect(abs(result.etaSquared - 0.526271186440678) < 1e-11)
}

@Test func chiSquareReportsCountsEffectsAndSparseExpectedCounts() throws {
    // Equal margins give E = 15 per cell, sum((O-E)^2/E) = 20/3,
    // and Cramér's V = sqrt((20/3) / 90).
    let rows = Array(repeating: "B", count: 45) + Array(repeating: "A", count: 45)
    let columns = ["Y", "X", "Z", "Y", "X", "Z"].enumerated().flatMap {
        Array(repeating: $0.element, count: [20, 15, 10, 10, 15, 20][$0.offset])
    }
    let result = try Inference.chiSquareIndependence(rows, columns)
    #expect(result.rowLabels == ["B", "A"])
    #expect(result.columnLabels == ["Y", "X", "Z"])
    #expect(result.observed == [[20, 15, 10], [10, 15, 20]])
    #expect(result.expected == [[15, 15, 15], [15, 15, 15]])
    #expect(result.sampleSize == 90)
    #expect(result.degreesOfFreedom == 2)
    #expect(abs(result.statistic - 20.0 / 3) < 1e-12)
    #expect(abs(result.pValue - 0.035673993347252395) < 1e-12)
    #expect(abs(result.cramersV - 0.2721655269759087) < 1e-12)
    #expect(!result.hasSparseExpectedCounts)

    let sparse = try Inference.chiSquareIndependence(["A"] + Array(repeating: "B", count: 9),
                                                     ["X"] + Array(repeating: "Y", count: 9))
    #expect(sparse.observed == [[1, 0], [0, 9]])
    #expect(sparse.expected == [[0.1, 0.9], [0.9, 8.1]])
    #expect(sparse.expectedBelowOne == 3)
    #expect(sparse.expectedBelowFive == 3)
    #expect(sparse.hasSparseExpectedCounts)
    #expect(sparse.pValue.isFinite)
}

@Test func tailsAndQuantilesAgainstIndependentReferences() {
    #expect(abs(Distributions.studentTSurvival(2.3, degreesOfFreedom: 6.75) - 0.02817063650475394) < 1e-12)
    #expect(abs(Distributions.studentTQuantile(0.975, degreesOfFreedom: 6.75) - 2.3824944002213555) < 1e-11)
    #expect(abs(Distributions.studentTQuantile(0.025, degreesOfFreedom: 6.75) + 2.3824944002213555) < 1e-11)
    #expect(Distributions.studentTQuantile(0.5, degreesOfFreedom: 6.75) == 0)
    #expect(abs(Distributions.fSurvival(7, numeratorDF: 2, denominatorDF: 9) - 0.014666146890146205) < 1e-12)
    // Chi-square(4) has survival exp(-x/2)*(1+x/2); Cauchy SF at large t tends to 1/(pi*t).
    #expect(abs(Distributions.chiSquareSurvival(20, degreesOfFreedom: 4) - 0.0004993992273873334) < 1e-14)
    #expect(abs(Distributions.studentTSurvival(1e180, degreesOfFreedom: 1) * 1e180 - 1 / Double.pi) < 1e-14)
    #expect(Distributions.chiSquareSurvival(0, degreesOfFreedom: 4) == 1)
    #expect(Distributions.fSurvival(.infinity, numeratorDF: 2, denominatorDF: 9) == 0)
    #expect(Distributions.studentTSurvival(1, degreesOfFreedom: 0).isNaN)
}

@Test func undefinedStudiesThrowInsteadOfReturningInventedStatistics() {
    #expect(throws: InferenceError.insufficientData) { try Inference.oneSampleT([1]) }
    #expect(throws: InferenceError.zeroVariance) { try Inference.oneSampleT([2, 2, 2]) }
    #expect(throws: InferenceError.zeroVariance) { try Inference.pairedT([1, 2, 3], [2, 3, 4]) }
    #expect(throws: InferenceError.zeroVariance) { try Inference.welchT([1, 1], [4, 4]) }
    #expect(throws: InferenceError.mismatchedRows) { try Inference.pairedT([1, 2], [2]) }
    #expect(throws: InferenceError.nonFiniteInput) { try Inference.pairedT([1, .nan], [2, 3]) }
    #expect(throws: InferenceError.invalidConfidenceLevel) { try Inference.oneSampleT([1, 2], confidence: 1) }
    #expect(throws: InferenceError.insufficientData) { try Inference.oneWayANOVA([1, 2], groups: ["a", "b"]) }
    #expect(throws: InferenceError.zeroVariance) {
        try Inference.oneWayANOVA([0, 0, 0, 1, 1, 1, 3, 3, 3], groups: ["a", "a", "a", "b", "b", "b", "c", "c", "c"])
    }
    #expect(throws: InferenceError.insufficientData) { try Inference.chiSquareIndependence(["a", "a"], ["x", "y"]) }
    #expect(throws: InferenceError.mismatchedRows) { try Inference.groupedSummary([1, 2], groups: ["a"]) }
    let categories = (0...1_000).map(String.init)
    #expect(throws: InferenceError.tooManyCells) { try Inference.chiSquareIndependence(categories, categories) }
}

private func checkInterval(_ interval: ConfidenceInterval, lower: Double, upper: Double) throws {
    #expect(interval.level == 0.95)
    #expect(abs((try #require(interval.lower)) - lower) < 1e-10)
    #expect(abs((try #require(interval.upper)) - upper) < 1e-10)
}

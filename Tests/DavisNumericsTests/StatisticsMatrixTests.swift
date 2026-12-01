import Testing
import DavisNumerics
import DavisTestSupport

@Test func quartilesUseLinearInterpolationOfFiniteValues() {
    let q = Statistics.quartiles([10, .nan, 2, .infinity, 6, 4])
    #expect(q.n == 4)
    #expect([q.min, q.q1, q.median, q.q3, q.max] == [2, 3.5, 5, 7, 10])
    #expect(Statistics.quartiles([]).q1.isNaN)
    #expect(Statistics.quartiles([5]).q3 == 5)
}

@Test func correlationsUseAlignedFinitePairsAndAverageTiedRanks() {
    let x: [Double] = [1, 1, 99, 2, 3, .infinity, 10]
    let y: [Double] = [1, 3, .nan, 2, 4, 99]
    let pearson = Statistics.correlation(x, y)
    let spearman = Statistics.correlation(x, y, ranked: true)
    #expect(pearson.n == 4 && spearman.n == 4)
    #expect(abs(pearson.coefficient - 0.674199862463242) < 1e-12)
    #expect(abs(spearman.coefficient - 0.632455532033676) < 1e-12)
    #expect(Statistics.correlation([0, 0], [1, 2]).coefficient.isNaN)
    #expect(Statistics.correlation([1, .nan], [0, 2], ranked: true).coefficient.isNaN)
    let big = Double.greatestFiniteMagnitude
    #expect(abs(Statistics.correlation([-big, 0, big], [big, 0, -big]).coefficient + 1) < 1e-12)
    #expect(abs(Statistics.correlation([1e15, 1e15 + 1, 1e15 + 2], [1, 2, 3]).coefficient - 1) < 1e-12)
}

@Test func invalidStatisticsBoundsDoNotIndexOrAllocate() {
    #expect(Statistics.percentile([], 50).isNaN)
    for percentile in [-1, 101, Double.nan, .infinity] {
        #expect(Statistics.percentile([1, 2], percentile).isNaN)
    }
    #expect(Statistics.histogram([1, 2], begin: 0, end: 1, binSize: 1e-20).isEmpty)
    #expect(Statistics.histogram([1, 2], begin: 0, end: .infinity, binSize: 1).isEmpty)
    #expect(Statistics.histogram([0, 1], begin: 0, end: 1, binSize: 0.5) == [1, 1])
    let options = Statistics.automaticBins([0, 1, .infinity])
    #expect(options.end == 1 && options.binSize.isFinite)
}

@Test func matrixAndSmoothingSettingsCannotOverflowIndices() {
    #expect(Contours.lines(values: [1], rows: .max, columns: 2, level: 0).isEmpty)
    #expect(Smoothing.savitzkyGolay([1, 2], left: .max, right: 1, order: 1) == [1, 2])
    #expect(Smoothing.savitzkyGolay([], left: 0, right: 0, order: 0).isEmpty)
    #expect(SpecialFunctions.besselJ(.min, 1).isNaN)
    #expect(SpecialFunctions.besselY(.max, 1).isNaN)
    #expect(SpecialFunctions.besselJnZero(.max, 1).isNaN)
}

@Test func summaryAndPercentilesMatchReference() {
    let y = ReferenceData.S03().y
    let summary = Statistics.summary(y)
    #expect(summary.n == Int(Goldens.value("statistics.n")))
    Goldens.expectClose(summary.sum, Goldens.value("statistics.sum"), rel: 1e-12)
    Goldens.expectClose(summary.mean, Goldens.value("statistics.mean"), rel: 1e-12)
    Goldens.expectClose(summary.sd, Goldens.value("statistics.sd_sample"), rel: 1e-12)
    Goldens.expectClose(summary.variance, Goldens.value("statistics.variance_sample"), rel: 1e-12)
    Goldens.expectClose(summary.se, Goldens.value("statistics.se_mean"), rel: 1e-12)
    Goldens.expectClose(summary.min, Goldens.value("statistics.min"), rel: 1e-12)
    Goldens.expectClose(summary.max, Goldens.value("statistics.max"), rel: 1e-12)
    #expect(summary.iMin == Int(Goldens.value("statistics.imin_0based")))
    #expect(summary.iMax == Int(Goldens.value("statistics.imax_0based")))
    Goldens.expectClose(summary.median, Goldens.value("statistics.median"), rel: 1e-12)

    let percentiles = Goldens.object("statistics.percentiles")
    for (key, expected) in percentiles {
        Goldens.expectClose(Statistics.percentile(y, Double(key) ?? .nan), Goldens.number(expected), rel: 1e-12)
    }
}

@Test func histogramMatchesReference() {
    let counts = Statistics.histogram(
        Goldens.doubles("histogram.values"),
        begin: Goldens.value("histogram.begin"),
        end: Goldens.value("histogram.end"),
        binSize: Goldens.value("histogram.bin_size")
    )
    #expect(counts == Goldens.ints("histogram.counts"))
}

@Test func automaticBinsFollowsFreedmanDiaconisRules() {
    let values = [1.0, 2, 2, 3, 3, 3, 4, 4, 5, 6]
    let bins = Statistics.automaticBins(values)
    #expect(bins.begin == 1)
    #expect(bins.end == 6)
    #expect(bins.binSize > 0)
    #expect((bins.end - bins.begin) / bins.binSize >= 5)
    #expect((bins.end - bins.begin) / bins.binSize <= 100)

    let zeroIQR = Statistics.automaticBins([1, 1, 1, 1, 2])
    #expect((zeroIQR.end - zeroIQR.begin) / zeroIQR.binSize == 10)
}

@Test func matrixOperationsMatchReference() {
    let rows = Goldens.matrix("matrix.m")
    let flat = rows.flatMap { $0 }
    let matrix = Matrix2D(rows: 3, columns: 3, values: flat)
    Goldens.expectClose(LinearAlgebra.determinant(matrix), Goldens.value("matrix.determinant"), rel: 1e-12)

    let inverse = LinearAlgebra.inverse(matrix)
    #expect(inverse != nil)
    if let inverse {
        let expected = Goldens.matrix("matrix.inverse").flatMap { $0 }
        Goldens.expectClose(inverse.values, expected, rel: 1e-12)
    }

    let solution = [1.0, 2.0, 3.0]
    var rhs: [Double] = []
    for row in rows {
        rhs.append(zip(row, solution).reduce(0.0) { $0 + $1.0 * $1.1 })
    }
    let solved = LinearAlgebra.solve(matrix, rhs)
    #expect(solved != nil)
    if let solved {
        Goldens.expectClose(solved, solution, abs: 1e-12)
    }
}

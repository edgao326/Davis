import DavisNumerics
import DavisTestSupport
import Foundation
import Testing

@testable import DavisCore

private func stateWithTable(x: [Double], y: [Double]) -> (ProjectState, UUID, UUID, UUID) {
    var p = ProjectState()
    guard let t = try? p.addTable(name: "Data", rows: x.count, columns: 2),
        let table = p.tables[t]
    else { fatalError() }
    p.tables[t]?.columns[0].values = .number(x)
    p.tables[t]?.columns[0].name = "x"
    p.tables[t]?.columns[1].values = .number(y)
    p.tables[t]?.columns[1].name = "y"
    return (p, t, table.columns[0].id, table.columns[1].id)
}

private func run(_ p: inout ProjectState, _ spec: DerivationSpec) throws -> Derivation {
    let id = try p.addDerivation(name: "a", spec: spec)
    DerivationEngine.update(&p)
    guard let d = p.derivations[id] else {
        Issue.record("missing derivation")
        throw EditError("missing")
    }
    if case .failed(let m) = d.status {
        Issue.record("derivation failed: \(m)")
    }
    return d
}

private func column(_ p: ProjectState, _ d: Derivation, _ index: Int) -> [Double] {
    let table = p.tables[d.output.table]
    guard let id = d.output.columns.indices.contains(index) ? d.output.columns[index] : nil,
        let column = table?.columns.first(where: { $0.id == id }),
        case .number(let a) = column.values
    else { return [] }
    return a
}

@Test func columnStatisticsMatchGoldenSummary() throws {
    let s = ReferenceData.S03()
    var p = ProjectState()
    let t = try p.addTable(name: "T", rows: s.y.count, columns: 2)
    p.tables[t]?.columns[0].values = .number(s.x)
    p.tables[t]?.columns[1].values = .number(s.y)
    let yID = try #require(p.tables[t]?.columns[1].id)
    let d = try run(&p, .statistics(.init(table: t, columns: [yID])))
    #expect(column(p, d, 0).isEmpty)  // "Column" is text
    let names = p.tables[d.output.table]?.columns[0].values
    guard case .text(let n) = names else {
        Issue.record()
        return
    }
    #expect(n == ["B"])
    Goldens.expectClose(column(p, d, 1)[0], Goldens.value("statistics.n"), abs: 1e-12)
    Goldens.expectClose(column(p, d, 2)[0], Goldens.value("statistics.mean"), abs: 1e-10)
    Goldens.expectClose(column(p, d, 3)[0], Goldens.value("statistics.sd_sample"), abs: 1e-10)
    Goldens.expectClose(column(p, d, 4)[0], Goldens.value("statistics.variance_sample"), abs: 1e-10)
    Goldens.expectClose(column(p, d, 5)[0], Goldens.value("statistics.se_mean"), abs: 1e-10)
    Goldens.expectClose(column(p, d, 6)[0], Goldens.value("statistics.sum"), abs: 1e-10)
    Goldens.expectClose(column(p, d, 7)[0], Goldens.value("statistics.min"), abs: 1e-12)
    Goldens.expectClose(column(p, d, 8)[0], Goldens.value("statistics.imin_0based"), abs: 1e-12)
    Goldens.expectClose(column(p, d, 9)[0], Goldens.value("statistics.max"), abs: 1e-12)
    Goldens.expectClose(column(p, d, 10)[0], Goldens.value("statistics.imax_0based"), abs: 1e-12)
    Goldens.expectClose(column(p, d, 11)[0], Goldens.value("statistics.median"), abs: 1e-12)
}

@Test func rowStatisticsOutputs() throws {
    var p = ProjectState()
    let t = try p.addTable(name: "T", rows: 3, columns: 2)
    p.tables[t]?.columns[0].values = .number([1, 2, 3])
    p.tables[t]?.columns[1].values = .number([4, 5, 6])
    let ids = try #require(p.tables[t]?.columns.map { $0.id })
    let d = try run(&p, .statistics(.init(table: t, columns: ids, kind: .rows)))
    #expect(column(p, d, 0) == [1, 2, 3])
    #expect(column(p, d, 1) == [2, 2, 2])
    #expect(column(p, d, 2) == [2.5, 3.5, 4.5])
    #expect(column(p, d, 5) == [5, 7, 9])
    #expect(column(p, d, 6) == [1, 2, 3])
    #expect(column(p, d, 7) == [4, 5, 6])
}

@Test func quartilesRespectMasksAndRowRange() throws {
    var (p, t, x, y) = stateWithTable(x: [1, 2, 3, 4, 100], y: [9, 99, .nan, 3, 6])
    try p.mask(table: t, column: 1, rows: 1..<2)
    let d = try run(&p, .statistics(.init(table: t, columns: [x, y], rows: 0..<4, kind: .quartiles)))
    #expect(p.tables[d.output.table]?.columns.map(\.name) == ["Column", "n", "Min", "Q1", "Median", "Q3", "Max", "IQR"])
    #expect(column(p, d, 1) == [4, 2])
    #expect(column(p, d, 3) == [1.75, 4.5])
    #expect(column(p, d, 4) == [2.5, 6])
    #expect(column(p, d, 7) == [1.5, 3])
}

@Test func correlationRecomputesWithColumnEditsAndMasks() throws {
    var (p, t, x, y) = stateWithTable(x: [1, 50, 3, 4, 5], y: [2, .nan, 6, 98, 10])
    try p.mask(table: t, column: 1, rows: 3..<4)
    let d = try run(&p, .statistics(.init(table: t, columns: [x, y], kind: .pearson)))
    #expect(column(p, d, 2) == [3])
    #expect(abs(column(p, d, 3)[0] - 1) < 1e-12)

    try p.setValues(table: t, column: 1, values: [10, .nan, 6, 98, 2])
    DerivationEngine.update(&p)
    #expect(abs(column(p, d, 3)[0] + 1) < 1e-12)

    try p.mask(table: t, column: 0, rows: 0..<4)
    DerivationEngine.update(&p)
    #expect(column(p, d, 2) == [1])
    #expect(column(p, d, 3)[0].isNaN)
    #expect(p.derivations[d.id]?.result?.message == "At least two paired values are needed.")
}

@Test func fftAnalysisMatchesGoldenN8() throws {
    let object = Goldens.object("fft.n8")
    let input = Goldens.doubleArray(object["input"])
    var (p, t, _, real) = stateWithTable(x: (0..<input.count).map { Double($0) }, y: input)
    let d = try run(&p, .fft(.init(table: t, real: real, interval: 1)))
    Goldens.expectClose(
        Array(column(p, d, 1).prefix(4)),
        Array(Goldens.doubleArray(object["re"]).prefix(4)), abs: 1e-10)
    Goldens.expectClose(
        Array(column(p, d, 2).prefix(4)),
        Array(Goldens.doubleArray(object["im"]).prefix(4)), abs: 1e-10)
    Goldens.expectClose(
        Array(column(p, d, 3).prefix(4)),
        Array(Goldens.doubleArray(object["amplitude"]).prefix(4)), abs: 1e-10)
    #expect(column(p, d, 0).prefix(2).elementsEqual([0, 0.125]))
}

@Test func fftFilterMatchesGolden() throws {
    let signal = ReferenceData.D_signal().y
    var (p, t, xID, y) = stateWithTable(
        x: (0..<signal.count).map { Double($0) * 0.004 },
        y: signal)
    _ = t
    let spec = FFTFilterSpec(input: .init(table: t, x: xID, y: y), kind: .low, f1: 10)
    let d = try run(&p, .fftFilter(spec))
    Goldens.expectClose(
        Array(column(p, d, 1).prefix(5)),
        Goldens.doubles("fft_filter.low_pass_10Hz_first5"), abs: 1e-9)
}

@Test func smoothMatchesGoldenMovingAverage() throws {
    let signal = ReferenceData.D_signal().y
    var (p, t, _, y) = stateWithTable(x: (0..<signal.count).map { Double($0) }, y: signal)
    _ = t
    let d = try run(
        &p,
        .smooth(
            .init(
                input: .init(table: t, x: nil, y: y),
                method: .movingAverage(points: 5))))
    Goldens.expectClose(
        Array(column(p, d, 1).prefix(6)),
        Goldens.doubles("smoothing.moving_average_D_signal_5_first6"), abs: 1e-10)
}

@Test func interpolateMatchesGolden() throws {
    let s = ReferenceData.S03()
    var (p, t, x, y) = stateWithTable(x: s.x, y: s.y)
    _ = t
    let query = Goldens.doubles("interpolation.query_x")
    // query_x lies on a regular 1.0–11.0 grid with step 0.01.
    let indices = query.map { q -> Int in
        Int(((q - 1.0) / 0.01).rounded())
    }
    for (method, group) in [
        (InterpolateMethod.linear, "linear"),
        (.cubic, "cubic_natural_spline"), (.akima, "akima"),
    ] {
        let spec = InterpolateSpec(
            input: .init(table: t, x: x, y: y), method: method,
            from: 1.0, to: 11.0, points: 1001)
        let d = try run(&p, .interpolate(spec))
        let out = column(p, d, 1)
        let grid = column(p, d, 0)
        for (i, gridIndex) in indices.enumerated() {
            Goldens.expectClose(grid[gridIndex], query[i], abs: 1e-12)
            Goldens.expectClose(
                out[gridIndex],
                Goldens.doubles("interpolation.\(group)")[i], abs: 1e-10)
        }
        _ = try? p.removeDerivation(d.id, keepOutputs: false)
    }
}

@Test func integrateMatchesGoldenAndReportsArea() throws {
    let s = ReferenceData.S03()
    var (p, t, x, y) = stateWithTable(x: s.x, y: s.y)
    _ = t
    let d = try run(&p, .integrate(.init(input: .init(table: t, x: x, y: y))))
    let result = try #require(d.result)
    Goldens.expectClose(
        result.statistics["area"] ?? .nan,
        Goldens.value("integration.trapezoid"), rel: 1e-10)
    // Running integral ends at the total area.
    Goldens.expectClose(
        column(p, d, 1).last ?? .nan,
        Goldens.value("integration.trapezoid"), rel: 1e-10)
    // Cubic method.
    var p2 = ProjectState()
    let t2 = try p2.addTable(name: "T", rows: s.x.count, columns: 2)
    p2.tables[t2]?.columns[0].values = .number(s.x)
    p2.tables[t2]?.columns[1].values = .number(s.y)
    let x2 = try #require(p2.tables[t2]?.columns[0].id)
    let y2 = try #require(p2.tables[t2]?.columns[1].id)
    let d2 = try run(
        &p2,
        .integrate(
            .init(
                input: .init(table: t2, x: x2, y: y2),
                method: .cubic)))
    Goldens.expectClose(
        d2.result?.statistics["area"] ?? .nan,
        Goldens.value("integration.cubic_natural_spline"), rel: 1e-10)
}

@Test func differentiateMatchesGolden() throws {
    let s = ReferenceData.S03()
    var (p, t, x, y) = stateWithTable(x: s.x, y: s.y)
    _ = t
    let d = try run(&p, .differentiate(.init(input: .init(table: t, x: x, y: y))))
    Goldens.expectClose(column(p, d, 1), Goldens.doubles("differentiation.dy_dx"), abs: 1e-12)
}

@Test func correlateMatchesGolden() throws {
    let x = Goldens.doubles("correlation.x")
    let y = Goldens.doubles("correlation.y")
    var p = ProjectState()
    let t = try p.addTable(name: "T", rows: x.count, columns: 2)
    p.tables[t]?.columns[0].values = .number(x)
    var yPadded = y
    yPadded += [Double](repeating: .nan, count: x.count - y.count)
    p.tables[t]?.columns[1].values = .number(yPadded)
    let ids = try #require(p.tables[t]?.columns.map { $0.id })
    let d = try run(&p, .correlate(.init(table: t, x: ids[0], y: ids[1])))
    Goldens.expectClose(column(p, d, 0), Goldens.doubles("correlation.lags"), abs: 1e-12)
    Goldens.expectClose(
        column(p, d, 1), Goldens.doubles("correlation.correlate_full"),
        abs: 1e-10)
}

@Test func convolveMatchesGolden() throws {
    let signal = Goldens.doubles("convolution.signal")
    let response = Goldens.doubles("convolution.response")
    var p = ProjectState()
    let t = try p.addTable(name: "T", rows: signal.count, columns: 2)
    p.tables[t]?.columns[0].values = .number(signal)
    var padded = response
    padded += [Double](repeating: .nan, count: signal.count - response.count)
    p.tables[t]?.columns[1].values = .number(padded)
    let ids = try #require(p.tables[t]?.columns.map { $0.id })
    let d = try run(&p, .convolve(.init(table: t, signal: ids[0], response: ids[1])))
    Goldens.expectClose(
        column(p, d, 1), Goldens.doubles("convolution.convolve_same"),
        abs: 1e-10)
}

@Test func matrixFormulaFillsMatrix() throws {
    var p = ProjectState()
    let m = try p.addMatrix(name: "M", rows: 3, columns: 3)
    _ = try p.addDerivation(name: "f", spec: .matrixFormula(.init(matrix: m, expression: "i+j")))
    DerivationEngine.update(&p)
    #expect(p.matrices[m]?.values == [2, 3, 4, 3, 4, 5, 4, 5, 6])
    #expect(p.matrices[m]?.formula == "i+j")
}

@Test func fitOutputsXFitAndResidualColumns() throws {
    let s = ReferenceData.S03()
    var (p, t, x, y) = stateWithTable(x: s.x, y: s.y)
    var spec = FitSpec(input: .init(table: t, x: x, y: y), model: .polynomial(order: 2))
    spec.residuals = true
    let d = try run(&p, .fit(spec))
    guard case .ok = d.status else {
        Issue.record("fit failed")
        return
    }
    let names = p.tables[d.output.table]?.columns.map { $0.name }
    #expect(names == ["x", "fit", "x data", "residual"])
    // Residual = y - fit at the data x.
    let dataX = column(p, d, 2)
    let residual = column(p, d, 3)
    let fit = column(p, d, 1)
    for i in 0..<min(3, residual.count) {
        Goldens.expectClose(residual[i], s.y[i] - fit[i], abs: 1e-9)
        #expect(dataX[i] == s.x[i])
    }
}

@Test func frequencyCountMatchesManualBins() throws {
    var (p, t, xID, _) = stateWithTable(x: [0.5, 1.2, 1.7, 2.1, 2.9, 3.5, .nan, 3.9], y: Array(repeating: 0, count: 8))
    let d = try run(&p, .frequencyCount(.init(table: t, column: xID, begin: 0, end: 4, binSize: 1)))
    #expect(column(p, d, 0) == [0, 1, 2, 3])
    #expect(column(p, d, 1) == [1, 2, 2, 2])
    #expect(column(p, d, 2) == [1, 3, 5, 7])
    let percent = column(p, d, 3)
    #expect(percent.count == 4)
    Goldens.expectClose(percent[0], 100.0 / 7.0, abs: 1e-12)
    #expect(percent[3] == 100)
    #expect(d.result?.statistics["n"] == 7)
    #expect(d.result?.statistics["bins"] == 4)
}

@Test func frequencyCountSkipsMaskedRowsAndFollowsEdits() throws {
    var (p, t, xID, _) = stateWithTable(x: [1, 2, 3, 4], y: [0, 0, 0, 0])
    p.tables[t]?.columns[0].masked.insert(0)
    let d = try run(&p, .frequencyCount(.init(table: t, column: xID, begin: 0, end: 5, binSize: 5)))
    #expect(column(p, d, 1) == [3])
    try p.setCell(table: t, column: 0, row: 3, text: "10")
    DerivationEngine.update(&p)
    #expect(column(p, d, 1) == [2])
}

@Test func frequencyCountAutomaticBinsCoverEveryValue() throws {
    let values = (0..<200).map { Double($0 % 37) * 0.25 }
    var (p, t, xID, _) = stateWithTable(x: values, y: values)
    let d = try run(&p, .frequencyCount(.init(table: t, column: xID)))
    let quantity = column(p, d, 1)
    #expect(quantity.count > 1)
    #expect(quantity.reduce(0, +) == 200)
    #expect(column(p, d, 3).last == 100)
}

@Test func frequencyCountRejectsBadBins() throws {
    var (p, t, xID, _) = stateWithTable(x: [1, 2], y: [0, 0])
    let id = try p.addDerivation(
        name: "f", spec: .frequencyCount(.init(table: t, column: xID, begin: 3, end: 1, binSize: 1)))
    DerivationEngine.update(&p)
    guard case .failed(let message)? = p.derivations[id]?.status else {
        Issue.record("expected failure")
        return
    }
    #expect(message.contains("bin width"))
}

import DavisTestSupport
import Testing
@testable import DavisCore

private func value(_ state: ProjectState, output: OutputTarget, column: Int, row: Int) -> Double? {
    guard case .number(let values) = state.tables[output.table]?.columns[column].values else { return nil }
    return values[row]
}

@Test func fftKeepsScopedRowsAndAlignedComplexSamplesAcrossLiveEdits() throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Signal", rows: 7, columns: 3)
    try state.setValues(table: table, column: 0, values: [0, 0.5, 1, 1.5, 2, 2.5, 3])
    try state.setValues(table: table, column: 1, values: [90, .nan, 1, 3, 5, 7, 80])
    try state.setValues(table: table, column: 2, values: [70, 30, 2, 4, 6, 8, 60])
    let columns = try #require(state.tables[table]?.columns)
    let scope = RowScope(rows: 1..<6)
    let id = try state.addDerivation(name: "FFT", spec: .fft(.init(
        table: table, real: columns[1].id, imaginary: columns[2].id, x: columns[0].id,
        shift: true, scope: scope)))
    DerivationEngine.update(&state)
    let output = try #require(state.derivations[id]?.output)
    let frequency = try #require(state.tables[output.table]?.columns[0].values)
    #expect(frequency == .number([-1, -0.5, 0, 0.5]))
    #expect(value(state, output: output, column: 1, row: 2) == 16)
    #expect(value(state, output: output, column: 2, row: 2) == 20)
    #expect(state.derivations[id]?.result?.statistics["excludedRows"] == 1)
    #expect(state.derivations[id]?.result?.provenance?.rowScope == scope)

    try state.setCell(table: table, column: 1, row: 2, text: "2")
    DerivationEngine.update(&state)
    #expect(state.derivations[id]?.output == output)
    #expect(value(state, output: output, column: 1, row: 2) == 17)
    #expect(state.derivations[id]?.runRevision == 2)
    try state.mask(table: table, column: 2, rows: 3..<4)
    DerivationEngine.update(&state)
    guard case .failed(_, true)? = state.analysisState(of: id) else {
        Issue.record("Expected an uneven-sampling failure preserving the last successful values.")
        return
    }
    #expect(value(state, output: output, column: 1, row: 2) == 17)
}

@Test func smoothAndFilterKeepLinkedOutputsAndDoNotReadErrorBars() throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Signal", rows: 6, columns: 3)
    try state.setValues(table: table, column: 0, values: [0, 1, 2, 3, 4, 5])
    try state.setValues(table: table, column: 1, values: [0, 1, 2, 1, 0, 4])
    let columns = try #require(state.tables[table]?.columns)
    let range = DataRange(table: table, x: columns[0].id, y: columns[1].id,
        yError: columns[2].id, rows: 1..<5)
    let smooth = try state.addDerivation(name: "Smooth", spec: .smooth(.init(input: range, method: .movingAverage(points: 3))))
    let filter = try state.addDerivation(name: "Filter", spec: .fftFilter(.init(input: range, kind: .low, f1: 0.1)))
    DerivationEngine.update(&state)
    let smoothOutput = try #require(state.derivations[smooth]?.output)
    let filterOutput = try #require(state.derivations[filter]?.output)
    #expect(state.tables[smoothOutput.table]?.columns[0].values == .number([1, 2, 3, 4]))
    #expect(state.tables[filterOutput.table]?.columns[1].values == .number([1, 1, 1, 1]))
    try state.setCell(table: table, column: 1, row: 2, text: "6")
    DerivationEngine.update(&state)
    #expect(state.derivations[smooth]?.output == smoothOutput)
    #expect(state.derivations[filter]?.output == filterOutput)
    #expect(state.tables[smoothOutput.table]?.columns[1].values == .number([1, 8.0 / 3, 7.0 / 3, 0]))
    #expect(state.tables[filterOutput.table]?.columns[1].values == .number([2, 2, 2, 2]))
}

@Test func fftAmplitudeStaysFiniteWhenSquaringWouldOverflow() throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Signal", rows: 2, columns: 1)
    try state.setValues(table: table, column: 0, values: [1e200, 1e200])
    let column = try #require(state.tables[table]?.columns.first)
    let id = try state.addDerivation(name: "FFT", spec: .fft(.init(table: table, real: column.id)))
    DerivationEngine.update(&state)
    let output = try #require(state.derivations[id]?.output)
    #expect(value(state, output: output, column: 3, row: 0) == 2e200)
}

@Test func fftFilterRejectsCutoffsOutsideNyquistAndReversedBands() throws {
    var state = ProjectState()
    let table = try state.addTable(name: "Signal", rows: 4, columns: 2)
    try state.setValues(table: table, column: 0, values: [0, 2, 4, 6])
    try state.setValues(table: table, column: 1, values: [0, 1, 0, -1])
    let columns = try #require(state.tables[table]?.columns)
    let input = DataRange(table: table, x: columns[0].id, y: columns[1].id)
    let valid = try state.addDerivation(name: "Low pass", spec: .fftFilter(.init(input: input, kind: .low, f1: 0.25)))
    let aboveNyquist = try state.addDerivation(
        name: "Above Nyquist", spec: .fftFilter(.init(input: input, kind: .low, f1: 0.26)))
    let reversed = try state.addDerivation(
        name: "Reversed band", spec: .fftFilter(.init(input: input, kind: .bandPass, f1: 0.2, f2: 0.1)))
    DerivationEngine.update(&state)
    #expect(state.derivations[valid]?.result?.statistics["nyquist"] == 0.25)
    guard case .failed(let cutoff, false)? = state.analysisState(of: aboveNyquist),
        case .failed(let band, false)? = state.analysisState(of: reversed)
    else {
        Issue.record("Expected invalid cutoff and band to fail without producing results.")
        return
    }
    #expect(cutoff.contains("0.25"))
    #expect(band.contains("above the lower cutoff"))
}

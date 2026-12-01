import DavisTestSupport
import Foundation
import Testing
@testable import DavisCore

private func fixture(_ xs: [Double], _ ys: [Double]) throws -> (ProjectState, DataRange) {
    var state = ProjectState()
    let id = try state.addTable(name: "Data", rows: xs.count, columns: 4)
    try state.setValues(table: id, column: 0, values: xs)
    try state.setValues(table: id, column: 1, values: ys)
    let columns = try #require(state.tables[id]?.columns)
    return (state, DataRange(table: id, x: columns[0].id, y: columns[1].id, yError: columns[2].id))
}

@Test func linearFitReportsReferenceCoefficientsAndStudentIntervals() throws {
    var (state, input) = try fixture([1, 2, 3, 4, 5], [2, 4, 5, 8, 11])
    let id = try state.addDerivation(name: "Fit", spec: .fit(FitSpec(input: input, model: .linear)))
    DerivationEngine.update(&state)
    let result = try #require(state.derivations[id]?.result)
    let diagnostics = try #require(result.fitDiagnostics)
    Goldens.expectClose(result.parameters.map(\.value), [2.2, -0.6], abs: 1e-8)
    Goldens.expectClose(result.parameters.map(\.error), [0.23094010767585, 0.76594168620507], abs: 1e-8)
    Goldens.expectClose(diagnostics.intervals.map(\.lower), [1.46504550758504, -3.03756828932653], abs: 1e-8)
    Goldens.expectClose(diagnostics.intervals.map(\.upper), [2.93495449241496, 1.83756828932653], abs: 1e-8)
    #expect(diagnostics.intervalLevel == 0.95)
    #expect(result.statistics["dof"] == 3)
    #expect(diagnostics.excludedRows == 0)
    Goldens.expectClose(diagnostics.samples.residuals, [0.4, 0.2, -1, -0.2, 0.6], abs: 1e-8)
    #expect(diagnostics.samples.observed == [2, 4, 5, 8, 11])
    #expect(diagnostics.samples.weights == [1, 1, 1, 1, 1])
    let encoded = try JSONEncoder().encode(result)
    #expect(try JSONDecoder().decode(AnalysisResult.self, from: encoded) == result)
}

@Test func customFitWeightsMatchSourceRowsAndIgnoreUnusedXAndYErrors() throws {
    var (state, input) = try fixture([0, 1, 2, 3, 4, 5, 6], [99, 2, 4, .nan, 8, 60, 120])
    let table = input.table
    let customID = try #require(state.tables[table]?.columns[3].id)
    try state.setValues(table: table, column: 3, values: [100, 1, 2, 3, 1, 10, 1])
    try state.mask(table: table, column: 3, rows: 6..<7)
    input.rows = 1..<7
    var fit = FitSpec(input: input, model: .linear)
    let ordinary = try state.addDerivation(name: "Ordinary", spec: .fit(fit))
    fit.weighting = .column(customID)
    let weighted = try state.addDerivation(name: "Weighted", spec: .fit(fit))
    DerivationEngine.update(&state)
    let original = try #require(state.derivations[ordinary]?.result)
    let result = try #require(state.derivations[weighted]?.result)
    let samples = try #require(result.fitDiagnostics?.samples)
    #expect(original.fitDiagnostics?.samples.sourceRows == [1, 2, 4, 5, 6])
    #expect(samples.sourceRows == [1, 2, 4, 5])
    #expect(samples.weights == [1, 0.25, 1, 0.01])
    #expect(result.fitDiagnostics?.excludedRows == 2)
    #expect(result.fitDiagnostics?.intervals.isEmpty == true)
    Goldens.expectClose(result.parameters.map(\.value), [2.27531721331, -0.45487191764], abs: 1e-7)
    #expect(original.parameters[0].value > result.parameters[0].value)
    let linkedError = try #require(input.yError)
    #expect(result.provenance?.inputs[linkedError] == nil)
    #expect(result.provenance?.inputs[customID] != nil)

    let oldOutput = try #require(state.derivations[weighted]?.output)
    try state.mask(table: table, column: 3, rows: 4..<5)
    DerivationEngine.update(&state)
    #expect(state.derivations[weighted]?.output == oldOutput)
    #expect(state.derivations[weighted]?.result?.fitDiagnostics?.samples.sourceRows == [1, 2, 5])
    #expect(state.derivations[weighted]?.runRevision == 2)
    #expect(state.derivations[ordinary]?.runRevision == 1)
}

@Test func lineRejectsSingularAndNoDegreesOfFreedomWithoutDiscardingThePreviousResult() throws {
    var (state, input) = try fixture([1, 2, 3], [2, 5, 7])
    let fit = FitSpec(input: input, model: .linear)
    let id = try state.addDerivation(name: "Line", spec: .fit(fit))
    DerivationEngine.update(&state)
    let previous = try #require(state.derivations[id]?.result)
    let output = try #require(state.derivations[id]?.output)
    try state.mask(table: input.table, column: 1, rows: 2..<3)
    DerivationEngine.update(&state)
    #expect(state.derivations[id]?.status == .failed("The fit needs at least 3 usable rows; 2 remain after exclusions."))
    #expect(state.derivations[id]?.result == previous)
    #expect(state.derivations[id]?.output == output)

    try state.unmask(table: input.table, column: 1, rows: 2..<3)
    try state.setValues(table: input.table, column: 0, values: [1, 1, 1])
    DerivationEngine.update(&state)
    #expect(state.derivations[id]?.status == .failed("A line needs at least two distinct X values. Choose a different X column or range."))
    #expect(state.derivations[id]?.result == previous)
}

@Test func polynomialAndFixedCoefficientsDoNotClaimIntervals() throws {
    var (state, input) = try fixture([1, 2, 3, 4, 5], [2, 4, 5, 8, 11])
    let polynomial = try state.addDerivation(name: "Polynomial", spec: .fit(FitSpec(input: input, model: .polynomial(order: 2))))
    let fixed = try state.addDerivation(name: "Fixed intercept",
        spec: .fit(FitSpec(input: input, model: .linear, initial: [1, 0], fixed: [false, true])))
    DerivationEngine.update(&state)
    let polyResult = try #require(state.derivations[polynomial]?.result)
    let fixedResult = try #require(state.derivations[fixed]?.result)
    #expect(polyResult.parameters.allSatisfy { $0.error.isFinite })
    #expect(polyResult.fitDiagnostics?.intervals.isEmpty == true)
    #expect(fixedResult.parameters[1].error.isNaN)
    #expect(fixedResult.fitDiagnostics?.intervals.isEmpty == true)
    let decoded = try JSONDecoder().decode(AnalysisResult.self, from: JSONEncoder().encode(fixedResult))
    #expect(decoded.parameters.map(\.value) == fixedResult.parameters.map(\.value))
    #expect(decoded.parameters[1].error.isNaN)
    #expect(decoded.fitDiagnostics == fixedResult.fitDiagnostics)
}

@Test func diagnosticsCanReadPreviouslySavedSampleOnlyResults() throws {
    struct SampleOnly: Encodable { let samples: FitDiagnostics.Samples }
    let samples = FitDiagnostics.Samples(sourceRows: [2], x: [1], observed: [2], fitted: [3], residuals: [-1], weights: [4])
    let encoded = try JSONEncoder().encode(SampleOnly(samples: samples))
    let diagnostics = try JSONDecoder().decode(FitDiagnostics.self, from: encoded)
    #expect(diagnostics.samples == samples)
    #expect(diagnostics.excludedRows == nil)
    #expect(diagnostics.weighting == nil)
    #expect(diagnostics.intervals.isEmpty)
}

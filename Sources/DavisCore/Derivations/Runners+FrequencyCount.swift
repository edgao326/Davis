import DavisNumerics
import Foundation

extension DerivationEngine {
    /// Bins the column's unmasked, finite values (SciDAVis Frequency Count):
    /// bin start, count, running count and running percentage of all values.
    static func runFrequencyCount(
        _ state: inout ProjectState, _ d: inout Derivation,
        _ s: FrequencyCountSpec
    ) throws {
        let all = try numeric(state, table: s.table, column: s.column, names: d.inputNames)
        let mask = state.tables[s.table]?.columns.first(where: { $0.id == s.column })?.masked ?? RowSet()
        let values = all.indices.filter { !mask.contains($0) && all[$0].isFinite }.map { all[$0] }
        guard !values.isEmpty else {
            throw EditError("The column has no numeric values to count.")
        }
        let bins = try frequencyBins(s, values: values)
        let counts = Statistics.histogram(values, begin: bins.begin, end: bins.end, binSize: bins.binSize)
        guard !counts.isEmpty else {
            throw EditError("Choose a positive bin width and an end above the start.")
        }
        var starts: [Double] = []
        var quantity: [Double] = []
        var sum: [Double] = []
        var percent: [Double] = []
        var running = 0
        for (index, count) in counts.enumerated() {
            running += count
            starts.append(bins.begin + Double(index) * bins.binSize)
            quantity.append(Double(count))
            sum.append(Double(running))
            percent.append(Double(running) / Double(values.count) * 100)
        }
        writeOutputs(&state, d.output, [.number(starts), .number(quantity), .number(sum), .number(percent)])
        let name = d.inputNames[s.column] ?? "column"
        d.result = AnalysisResult(
            title: "Frequency count of \(name)",
            statistics: [
                "n": Double(values.count), "counted": Double(running), "bins": Double(counts.count),
                "begin": bins.begin, "end": bins.end, "binWidth": bins.binSize,
            ])
    }

    private static func frequencyBins(
        _ s: FrequencyCountSpec, values: [Double]
    ) throws -> (begin: Double, end: Double, binSize: Double) {
        let auto = Statistics.automaticBins(values)
        if s.isAutomatic { return auto }
        let begin = s.begin ?? (values.min() ?? auto.begin)
        let end = s.end ?? (values.max() ?? auto.end)
        let binSize = s.binSize ?? auto.binSize
        guard binSize.isFinite, binSize > 0, begin.isFinite, end.isFinite, end > begin else {
            throw EditError("Choose a positive bin width and an end above the start.")
        }
        return (begin, end, binSize)
    }
}

import DavisNumerics
import Foundation

extension DerivationEngine {
    static func runQuartiles(
        _ state: inout ProjectState, _ d: inout Derivation, _ s: StatisticsSpec, table: Table
    ) throws {
        var names: [String] = []
        var numbers = [[Double]](repeating: [], count: 7)
        for id in s.columns {
            let column = try statisticsInput(state, d, s, table: table, id: id)
            let q = Statistics.quartiles(column.values)
            names.append(column.name)
            for (index, value) in [Double(q.n), q.min, q.q1, q.median, q.q3, q.max, q.q3 - q.q1].enumerated() {
                numbers[index].append(value)
            }
        }
        writeOutputs(&state, d.output, [.text(names)] + numbers.map(ColumnValues.number))
        d.result = AnalysisResult(
            title: "Quartiles of \(table.name)",
            statistics: ["columns": Double(names.count)])
    }

    static func runCoefficient(
        _ state: inout ProjectState, _ d: inout Derivation, _ s: StatisticsSpec, table: Table
    ) throws {
        guard s.columns.count == 2, s.columns[0] != s.columns[1] else {
            throw EditError("Select two different numeric columns.")
        }
        let a = try statisticsInput(state, d, s, table: table, id: s.columns[0])
        let b = try statisticsInput(state, d, s, table: table, id: s.columns[1])
        let ranked = s.kind == .spearman
        let result = Statistics.correlation(a.values, b.values, ranked: ranked)
        writeOutputs(&state, d.output, [
            .text([a.name]), .text([b.name]), .number([Double(result.n)]), .number([result.coefficient]),
        ])
        let method = ranked ? "Spearman" : "Pearson"
        var statistics = ["n": Double(result.n)]
        if result.coefficient.isFinite { statistics[ranked ? "ρ" : "r"] = result.coefficient }
        let message: String
        if result.n < 2 {
            message = "At least two paired values are needed."
        } else if !result.coefficient.isFinite {
            message = "Correlation is undefined when either column is constant."
        } else {
            message = ""
        }
        d.result = AnalysisResult(
            title: "\(method) correlation: \(a.name) and \(b.name)",
            statistics: statistics, message: message)
    }

    private static func statisticsInput(
        _ state: ProjectState, _ d: Derivation, _ s: StatisticsSpec, table: Table, id: UUID
    ) throws -> (name: String, values: [Double]) {
        let data = try numeric(state, table: s.table, column: id, names: d.inputNames)
        let column = table.columns.first(where: { $0.id == id })
        return (column?.name ?? "?", data.enumerated().map { row, value in
            (s.rows?.contains(row) ?? true) && column?.masked.contains(row) != true ? value : .nan
        })
    }
}

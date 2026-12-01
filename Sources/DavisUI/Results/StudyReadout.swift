import DavisCore
import Foundation

enum StudyReadout {
    static let interpretation = "A p-value is not the probability that the null hypothesis is true. A large p-value does not show that groups are equivalent, and association does not establish cause."

    static func number(_ value: Double) -> String {
        CellFormatter.display(value, format: .automatic(significant: 6))
    }

    static func value(_ value: Double, unit: String?) -> String {
        number(value) + (unit.map { " " + $0 } ?? "")
    }

    static func probability(_ p: Double) -> String {
        p < 1e-15 ? "< 1e−15" : "= " + number(p)
    }

    static func interval(_ estimate: StudyEstimate) -> String? {
        guard let level = estimate.level, estimate.lower != nil || estimate.upper != nil else { return nil }
        let lower = estimate.lower.map(number) ?? "−∞"
        let upper = estimate.upper.map(number) ?? "∞"
        let unit = estimate.unit.map { " " + $0 } ?? ""
        return "\(level.formatted(.percent)) CI: \(lower) to \(upper)\(unit)"
    }

    static func tests(_ result: StudyResult) -> [String] {
        result.tests.map { test in
            let dfs = [test.df, result.quantities.first { $0.id == "denominatorDF" }?.value].compactMap { $0 }
            let df = dfs.isEmpty ? "" : " · df " + dfs.map(number).joined(separator: ", ")
            let p = test.pValue.map { " · p " + probability($0) } ?? ""
            return "\(test.name) = \(number(test.statistic))\(df)\(p)"
        }
    }

    static func quantities(_ result: StudyResult) -> [StudyQuantity] {
        result.quantities.filter { $0.id != "denominatorDF" } + result.effectSizes
    }

    static func counts(_ counts: StudyCounts) -> [String] {
        var lines = ["\(counts.used) of \(counts.total) rows used"]
        let excluded = [(ExclusionReason.masked, "masked"), (.missing, "missing or non-finite"), (.outOfScope, "outside row scope")]
            .compactMap { reason, label in
                counts.excluded[reason].map { "\($0) \(label)" }
            }
        if !excluded.isEmpty { lines.append("Excluded: " + excluded.joined(separator: " · ")) }
        return lines
    }

    static func group(_ group: StudyGroupSummary) -> String {
        let stats = [("mean", group.mean), ("SD", group.sd), ("median", group.median)].compactMap { label, amount in
            amount.map { "\(label) " + value($0, unit: group.unit) }
        }
        return (["\(group.label): n = \(group.n)"] + stats).joined(separator: " · ")
    }

    static func textRows(_ result: StudyResult) -> [String] {
        var rows: [String] = []
        if let estimate = result.estimate {
            rows.append("\(estimate.label): \(value(estimate.value, unit: estimate.unit))")
            if let interval = interval(estimate) { rows.append(interval) }
        }
        rows += result.warnings.map(\.message) + tests(result)
        rows += quantities(result).map { "\($0.label): \(value($0.value, unit: $0.unit))" }
        rows += counts(result.counts) + result.groups.map(group)
        if let table = StudyContingency(result) {
            rows.append("Observed and expected counts")
            for (r, row) in table.rows.enumerated() {
                for (c, column) in table.columns.enumerated() {
                    rows.append("\(row) / \(column): \(table.cell(r, c))")
                }
            }
        }
        return rows
    }
}

struct StudyContingency {
    let rows: [String]
    let columns: [String]
    private let observed: [Double]
    private let expected: [Double]

    init?(_ result: StudyResult) {
        guard let table = result.diagnostics.first(where: { $0.kind == "contingency" }),
            let rows = table.rowLabels, !rows.isEmpty, let columns = table.columnLabels, !columns.isEmpty,
            let observed = table.series["observed"], let expected = table.series["expected"],
            expected.count == observed.count, observed.count % columns.count == 0,
            observed.count / columns.count == rows.count
        else { return nil }
        self.rows = rows
        self.columns = columns
        self.observed = observed
        self.expected = expected
    }

    func cell(_ row: Int, _ column: Int) -> String {
        let index = row * columns.count + column
        return "\(StudyReadout.number(observed[index])) (\(StudyReadout.number(expected[index])))"
    }
}

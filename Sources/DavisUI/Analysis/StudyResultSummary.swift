import DavisCore
import SwiftUI

struct StudyRowCounts: View {
    let counts: StudyCounts

    var body: some View {
        ForEach(StudyReadout.counts(counts), id: \.self) { Text($0) }
            .font(DS.Fonts.status)
            .foregroundStyle(DS.secondaryLabel)
    }
}

struct StudyResultSummary: View {
    let result: StudyResult
    @State private var showContingency: Bool

    init(result: StudyResult) {
        self.result = result
        let smallTable = StudyContingency(result).map { $0.rows.count * $0.columns.count <= 12 } ?? false
        _showContingency = State(initialValue: smallTable)
    }

    var body: some View {
        if let estimate = result.estimate {
            Text(estimate.label).font(DS.Fonts.section)
            Text(StudyReadout.value(estimate.value, unit: estimate.unit))
                .font(DS.Fonts.data)
                .frame(maxWidth: .infinity, alignment: .trailing)
            if let interval = StudyReadout.interval(estimate) {
                Text(interval).font(DS.Fonts.status).frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        ForEach(Array(result.warnings.enumerated()), id: \.offset) { _, warning in
            Label(warning.message, systemImage: "exclamationmark.triangle")
                .font(DS.Fonts.status)
        }
        ForEach(Array(StudyReadout.tests(result).enumerated()), id: \.offset) { _, test in
            Text(test).font(DS.Fonts.status)
        }
        ForEach(Array(StudyReadout.quantities(result).enumerated()), id: \.offset) { _, item in
            Text("\(item.label): \(StudyReadout.value(item.value, unit: item.unit))")
                .font(DS.Fonts.status)
        }
        StudyRowCounts(counts: result.counts)
        ForEach(Array(result.groups.enumerated()), id: \.offset) { _, group in
            Text(StudyReadout.group(group)).font(DS.Fonts.status)
        }
        if let table = StudyContingency(result) {
            DisclosureGroup(String(localized: "Observed and Expected Counts"), isExpanded: $showContingency) {
                contingency(table)
            }.font(DS.Fonts.control)
        }
        if !result.tests.isEmpty {
            DisclosureGroup(String(localized: "What This Means")) {
                Text(StudyReadout.interpretation).font(DS.Fonts.status).foregroundStyle(DS.secondaryLabel)
            }.font(DS.Fonts.control)
        }
    }

    private func contingency(_ table: StudyContingency) -> some View {
        let rows = Array(table.rows.prefix(10))
        let columns = Array(table.columns.prefix(8))
        return VStack(alignment: .leading, spacing: DS.Space.xs) {
            Text(String(localized: "Observed (expected)")).font(DS.Fonts.status)
            ScrollView(.horizontal) {
                Grid(alignment: .trailing, horizontalSpacing: DS.Space.s, verticalSpacing: DS.Space.xs) {
                    GridRow {
                        Text("")
                        ForEach(columns, id: \.self) { Text($0).font(DS.Fonts.section) }
                    }
                    ForEach(rows.indices, id: \.self) { row in
                        GridRow {
                            Text(rows[row]).font(DS.Fonts.section).gridColumnAlignment(.leading)
                            ForEach(columns.indices, id: \.self) { column in
                                Text(table.cell(row, column)).font(DS.Fonts.data)
                            }
                        }
                    }
                }.fixedSize(horizontal: true, vertical: false)
            }
            if rows.count < table.rows.count || columns.count < table.columns.count {
                Text(String(localized: "Showing the first \(rows.count) rows and \(columns.count) columns. Copy or export the result for all counts."))
                    .font(DS.Fonts.status)
            }
        }
    }
}

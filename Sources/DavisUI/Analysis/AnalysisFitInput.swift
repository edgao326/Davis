import DavisCore
import SwiftUI

struct AnalysisFitInput: View {
    let draft: AnalysisDraft
    let fit: FitSpec
    let table: DavisCore.Table?

    var body: some View {
        let hasRange = fit.input.xMin != nil || fit.input.xMax != nil
        LabeledRow(String(localized: "Range")) {
            VStack(alignment: .leading, spacing: DS.Space.xs) {
                Picker(
                    "",
                    selection: Binding(
                        get: { hasRange },
                        set: { useSelected in
                            var updated = fit
                            if useSelected {
                                if let pinned = draft.initialDataRange, pinned.xMin != nil || pinned.xMax != nil {
                                    updated.input.xMin = pinned.xMin
                                    updated.input.xMax = pinned.xMax
                                } else {
                                    updated.input.xMin = 0
                                    updated.input.xMax = 10
                                }
                            } else {
                                updated.input.xMin = nil
                                updated.input.xMax = nil
                            }
                            draft.spec = .fit(updated)
                        })
                ) {
                    Text(String(localized: "All")).tag(false)
                    Text(String(localized: "Selected range")).tag(true)
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
                .controlSize(.small)

                if hasRange {
                    HStack(spacing: DS.Space.xs) {
                        Text(String(localized: "From"))
                            .font(DS.Fonts.dataMeta)
                            .foregroundStyle(DS.secondaryLabel)
                        TextField(
                            "",
                            value: Binding(
                                get: { fit.input.xMin ?? 0 },
                                set: { v in
                                    var u = fit
                                    u.input.xMin = v
                                    draft.spec = .fit(u)
                                }),
                            format: .number)
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.small)
                        Text(String(localized: "To"))
                            .font(DS.Fonts.dataMeta)
                            .foregroundStyle(DS.secondaryLabel)
                        TextField(
                            "",
                            value: Binding(
                                get: { fit.input.xMax ?? 10 },
                                set: { v in
                                    var u = fit
                                    u.input.xMax = v
                                    draft.spec = .fit(u)
                                }),
                            format: .number)
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.small)
                    }
                }
            }
        }

        LabeledRow(String(localized: "Weighting")) {
            Picker(
                "",
                selection: Binding(
                    get: { fit.weighting },
                    set: { weighting in
                        var u = fit
                        u.weighting = weighting
                        draft.spec = .fit(u)
                    })
            ) {
                Text(String(localized: "None (equal weights)")).tag(FitWeighting.none)
                if fit.input.yError != nil || fit.weighting == .yError {
                    Text(String(localized: "Y error bars")).tag(FitWeighting.yError)
                }
                Text(String(localized: "Poisson counts")).tag(FitWeighting.poisson)
                ForEach(uncertaintyColumns, id: \.id) { column in
                    Text(String(localized: "σ: \(column.name)")).tag(FitWeighting.column(column.id))
                }
                if case .column(let id) = fit.weighting, !uncertaintyColumns.contains(where: { $0.id == id }) {
                    Text(String(localized: "Missing uncertainty column")).tag(FitWeighting.column(id))
                }
            }
            .labelsHidden()
            .accessibilityLabel(String(localized: "Weighting"))
            .controlSize(.small)
        }
        Text(weightingHint)
            .font(DS.Fonts.status)
            .foregroundStyle(DS.secondaryLabel)
    }

    private var uncertaintyColumns: [Column] {
        (table?.columns ?? []).filter { column in
            guard column.id != fit.input.x, column.id != fit.input.y,
                column.id != fit.input.yError, column.role != .xError
            else { return false }
            if case .number = column.values { return true }
            return false
        }
    }

    private var weightingHint: String {
        switch fit.weighting {
        case .none: return String(localized: "All usable points have equal weight. X error bars do not affect the fit.")
        case .poisson: return String(localized: "For positive counts, σ = √Y. Zero and negative counts are excluded.")
        case .yError, .column:
            return String(localized: "Enter positive Y standard uncertainties (σ). The fit weights each point by 1/σ².")
        }
    }
}

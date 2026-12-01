import DavisCore
import SwiftUI

struct AnalysisFitInput: View {
    let draft: AnalysisDraft
    let fit: FitSpec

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
            let wTag: Int = {
                switch fit.weighting {
                case .none: return 0
                case .yError: return 1
                case .poisson: return 2
                case .column: return 0
                }
            }()
            Picker(
                "",
                selection: Binding(
                    get: { wTag },
                    set: { tag in
                        var u = fit
                        u.weighting = tag == 1 ? .yError : (tag == 2 ? .poisson : .none)
                        draft.spec = .fit(u)
                    })
            ) {
                Text(String(localized: "None")).tag(0)
                Text(String(localized: "Y error bars")).tag(1)
                Text(String(localized: "Poisson")).tag(2)
            }
            .labelsHidden()
            .controlSize(.small)
        }
    }
}

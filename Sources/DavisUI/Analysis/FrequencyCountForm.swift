import DavisCore
import DavisNumerics
import SwiftUI

/// Bin settings of a Frequency Count: automatic, or begin, end and width.
struct FrequencyCountForm: View {
    @Bindable var draft: AnalysisDraft
    let spec: FrequencyCountSpec
    let state: ProjectState

    var body: some View {
        LabeledRow(String(localized: "Bins")) {
            Toggle(String(localized: "Automatic"), isOn: automatic)
                .controlSize(.small)
        }
        if !spec.isAutomatic {
            field(String(localized: "Begin"), \.begin)
            field(String(localized: "End"), \.end)
            field(String(localized: "Bin width"), \.binSize)
        }
    }

    private var automatic: Binding<Bool> {
        Binding(
            get: { spec.isAutomatic },
            set: { isOn in
                var u = spec
                if isOn {
                    u.begin = nil
                    u.end = nil
                    u.binSize = nil
                } else {
                    let bins = Statistics.automaticBins(values)
                    u.begin = bins.begin
                    u.end = bins.end
                    u.binSize = bins.binSize
                }
                draft.spec = .frequencyCount(u)
            })
    }

    private var values: [Double] {
        guard let column = state.tables[spec.table]?.columns.first(where: { $0.id == spec.column }),
            case .number(let a) = column.values
        else { return [] }
        return a
    }

    private func field(_ label: String, _ key: WritableKeyPath<FrequencyCountSpec, Double?>) -> some View {
        LabeledRow(label) {
            TextField(
                "",
                value: Binding(
                    get: { spec[keyPath: key] },
                    set: { var u = spec; u[keyPath: key] = $0; draft.spec = .frequencyCount(u) }),
                format: .number
            )
            .textFieldStyle(.roundedBorder)
            .controlSize(.small)
        }
    }
}

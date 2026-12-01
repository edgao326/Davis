import DavisCore
import SwiftUI

struct SignalMethodForm: View {
    static let registration = AnalysisFormRegistration(
        matches: { $0.isSignalMethod },
        makeMethodView: { draft, _ in AnyView(Self(draft: draft)) })

    let draft: AnalysisDraft

    @ViewBuilder var body: some View {
        switch draft.spec {
        case .fft(let fft): fftForm(fft)
        case .fftFilter(let filter): fftFilterForm(filter)
        case .smooth(let smooth): smoothForm(smooth)
        default: EmptyView()
        }
    }

    private func hint(_ label: String) -> some View {
        Text(label).font(DS.Fonts.status).foregroundStyle(DS.secondaryLabel)
    }

    @ViewBuilder
    private func fftForm(_ fft: FFTSpec) -> some View {
        hint(String(localized: "Find the frequencies in an evenly sampled signal. If X is not assigned, the default interval is one row."))
        Toggle(String(localized: "Set sample interval"), isOn: Binding(
            get: { fft.interval != nil },
            set: { useInterval in
                var updated = fft
                updated.interval = useInterval ? 1 : nil
                draft.spec = .fft(updated)
            }))
            .controlSize(.small)
        if let interval = fft.interval {
            LabeledRow(String(localized: "Interval")) {
                TextField("", value: Binding(
                    get: { interval },
                    set: { value in
                        var updated = fft
                        updated.interval = value
                        draft.spec = .fft(updated)
                    }), format: .number)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel(String(localized: "Sample interval"))
                    .controlSize(.small)
            }
        }
        Toggle(
            String(localized: "Inverse FFT"),
            isOn: Binding(
                get: { fft.inverse },
                set: { v in
                    var u = fft
                    u.inverse = v
                    draft.spec = .fft(u)
                }))
            .controlSize(.small)
        Toggle(
            String(localized: "Normalize amplitude"),
            isOn: Binding(
                get: { fft.normalize },
                set: { v in
                    var u = fft
                    u.normalize = v
                    draft.spec = .fft(u)
                }))
            .controlSize(.small)
        Toggle(
            String(localized: "Center zero frequency"),
            isOn: Binding(
                get: { fft.shift },
                set: { v in
                    var u = fft
                    u.shift = v
                    draft.spec = .fft(u)
                }))
            .controlSize(.small)
    }

    @ViewBuilder
    private func fftFilterForm(_ filter: FFTFilterSpec) -> some View {
        hint(String(localized: "Keep or remove parts of an evenly sampled signal. Cutoffs are in cycles per X unit (cycles per row without X)."))
        LabeledRow(String(localized: "Kind")) {
            Picker(
                "",
                selection: Binding(
                    get: { filter.kind },
                    set: { k in
                        var u = filter
                        u.kind = k
                        if k == .bandPass || k == .bandBlock, u.f2 == nil { u.f2 = u.f1 * 2 }
                        draft.spec = .fftFilter(u)
                    })
            ) {
                Text(String(localized: "Low-pass")).tag(FFTFilterKind.low)
                Text(String(localized: "High-pass")).tag(FFTFilterKind.high)
                Text(String(localized: "Band-pass")).tag(FFTFilterKind.bandPass)
                Text(String(localized: "Band-block")).tag(FFTFilterKind.bandBlock)
            }
            .labelsHidden()
            .controlSize(.small)
        }
        LabeledRow(filter.kind == .bandPass || filter.kind == .bandBlock ? String(localized: "Low freq") : String(localized: "Cutoff")) {
            TextField(
                "",
                value: Binding(
                    get: { filter.f1 },
                    set: { v in
                        var u = filter
                        u.f1 = v
                        draft.spec = .fftFilter(u)
                    }),
                format: .number)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel(String(localized: "Lower or single cutoff"))
                .controlSize(.small)
        }
        if filter.kind == .bandPass || filter.kind == .bandBlock {
            LabeledRow(String(localized: "High freq")) {
                TextField(
                    "",
                    value: Binding(
                        get: { filter.f2 ?? filter.f1 * 2 },
                        set: { v in
                            var u = filter
                            u.f2 = v
                            draft.spec = .fftFilter(u)
                        }),
                    format: .number)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel(String(localized: "Upper cutoff"))
                    .controlSize(.small)
            }
        }
        Toggle(
            String(localized: "Keep the signal mean"),
            isOn: Binding(
                get: { filter.keepDC },
                set: { v in
                    var u = filter
                    u.keepDC = v
                    draft.spec = .fftFilter(u)
                }))
            .controlSize(.small)
            .disabled(filter.kind == .low || filter.kind == .bandBlock)
    }

    @ViewBuilder
    private func smoothForm(_ smooth: SmoothSpec) -> some View {
        hint(String(localized: "Reduce short-term variation. The original signal is not changed."))
        let methodTag: Int = {
            switch smooth.method {
            case .savitzkyGolay: return 0
            case .movingAverage: return 1
            case .fft: return 2
            }
        }()
        LabeledRow(String(localized: "Method")) {
            Picker(
                "",
                selection: Binding(
                    get: { methodTag },
                    set: { tag in
                        var u = smooth
                        if tag == 0 { u.method = .savitzkyGolay(left: 2, right: 2, order: 2) }
                        else if tag == 1 { u.method = .movingAverage(points: 5) }
                        else { u.method = .fft(points: 5) }
                        draft.spec = .smooth(u)
                    })
            ) {
                Text(String(localized: "Savitzky-Golay")).tag(0)
                Text(String(localized: "Moving average")).tag(1)
                Text(String(localized: "FFT filter")).tag(2)
            }
            .labelsHidden()
            .controlSize(.small)
        }
        switch smooth.method {
        case .savitzkyGolay(let l, let r, let ord):
            LabeledRow(String(localized: "Window")) {
                HStack(spacing: DS.Space.xs) {
                    TextField("L", value: Binding(get: { l }, set: { var u = smooth; u.method = .savitzkyGolay(left: $0, right: r, order: ord); draft.spec = .smooth(u) }), format: .number)
                        .textFieldStyle(.roundedBorder).controlSize(.small)
                    TextField("R", value: Binding(get: { r }, set: { var u = smooth; u.method = .savitzkyGolay(left: l, right: $0, order: ord); draft.spec = .smooth(u) }), format: .number)
                        .textFieldStyle(.roundedBorder).controlSize(.small)
                    TextField("Ord", value: Binding(get: { ord }, set: { var u = smooth; u.method = .savitzkyGolay(left: l, right: r, order: $0); draft.spec = .smooth(u) }), format: .number)
                        .textFieldStyle(.roundedBorder).controlSize(.small)
                }
            }
        case .movingAverage(let pts), .fft(let pts):
            LabeledRow(String(localized: "Points")) {
                Stepper(
                    "\(pts)",
                    value: Binding(
                        get: { pts },
                        set: { p in
                            var u = smooth
                            if case .movingAverage = smooth.method { u.method = .movingAverage(points: p) }
                            else { u.method = .fft(points: p) }
                            draft.spec = .smooth(u)
                        }),
                    in: 2...501)
                    .controlSize(.small)
            }
        }
    }
}

extension DerivationSpec {
    var isSignalMethod: Bool {
        switch self {
        case .fft, .fftFilter, .smooth: true
        default: false
        }
    }
}

struct SignalResultSummary: View {
    let result: AnalysisResult

    var body: some View {
        Text(result.message)
        if let used = result.statistics["usedRows"], let excluded = result.statistics["excludedRows"] {
            Text(String(localized: "\(fitNumber(used)) samples used · \(fitNumber(excluded)) excluded"))
        }
        if let interval = result.statistics["samplingInterval"], let nyquist = result.statistics["nyquist"] {
            Text(String(localized: "Sample interval: \(fitNumber(interval))"))
            Text(String(localized: "Highest resolvable frequency: \(fitNumber(nyquist)) cycles per unit"))
        }
    }
}

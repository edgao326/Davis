import DavisCore
import SwiftUI

/// Middle-block forms for every analysis type (Part 3 M7 table).
struct AnalysisMiddleForm: View {
    @Bindable var draft: AnalysisDraft
    let state: ProjectState
    let onPickCentres: (() -> Void)?

    var body: some View {
        switch draft.spec {
        case .fit(let fit):
            fitMiddleBlock(fit)
        case .fft, .fftFilter, .smooth:
            SignalMethodForm(draft: draft)
        case .interpolate(let interp):
            interpolateForm(interp)
        case .integrate(let integ):
            integrateForm(integ)
        case .differentiate:
            Text(String(localized: "Central finite difference on the selected series."))
                .font(DS.Fonts.status)
                .foregroundStyle(DS.secondaryLabel)
        case .correlate(let corr):
            correlateForm(corr)
        case .convolve(let conv):
            convolveForm(conv)
        case .statistics(let stats):
            statisticsForm(stats)
        case .frequencyCount(let spec):
            FrequencyCountForm(draft: draft, spec: spec, state: state)
        case .columnFormula, .matrixFormula, .study:
            EmptyView()
        }
    }

    @ViewBuilder
    private func fitMiddleBlock(_ fit: FitSpec) -> some View {
        let fitBinding = Binding<FitSpec>(
            get: {
                if case .fit(let f) = draft.spec { return f }
                return fit
            },
            set: { draft.spec = .fit($0) }
        )

        FitModelPicker(draft: draft, fit: fit)

        switch fit.model {
        case .polynomial(let order):
            LabeledRow(String(localized: "Order")) {
                Stepper(
                    "\(order)",
                    value: Binding(
                        get: { order },
                        set: { newOrder in
                            var updated = fit
                            updated.model = .polynomial(order: min(9, max(1, newOrder)))
                            updated.initial = nil
                            draft.spec = .fit(updated)
                        }),
                    in: 1...9
                )
                .controlSize(.small)
            }
            FitParameterTable(fit: fitBinding, result: draft.lastResult)

        case .multiGauss(let peaks), .multiLorentz(let peaks):
            let isGauss: Bool = {
                if case .multiGauss = fit.model { return true }
                return false
            }()
            LabeledRow(String(localized: "Profile")) {
                Picker(
                    "",
                    selection: Binding(
                        get: { isGauss },
                        set: { g in
                            var updated = fit
                            updated.model = g ? .multiGauss(peaks: peaks) : .multiLorentz(peaks: peaks)
                            draft.spec = .fit(updated)
                        })
                ) {
                    Text(String(localized: "Gaussian")).tag(true)
                    Text(String(localized: "Lorentzian")).tag(false)
                }
                .labelsHidden()
                .controlSize(.small)
            }
            LabeledRow(String(localized: "Peaks")) {
                HStack(spacing: DS.Space.s) {
                    Stepper(
                        "\(peaks)",
                        value: Binding(
                            get: { peaks },
                            set: { n in
                                var updated = fit
                                updated.model = isGauss ? .multiGauss(peaks: n) : .multiLorentz(peaks: n)
                                draft.spec = .fit(updated)
                            }),
                        in: 1...8
                    )
                    .controlSize(.small)
                    Button(String(localized: "Pick Centres")) { onPickCentres?() }
                        .disabled(onPickCentres == nil)
                        .controlSize(.small)
                }
            }
            FitParameterTable(fit: fitBinding, result: draft.lastResult)

        case .custom(let expr, _):
            LabeledRow(String(localized: "Name")) {
                TextField("", text: $draft.customFunctionName)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.small)
            }
            VStack(alignment: .leading, spacing: DS.Space.xs) {
                Text(String(localized: "Expression"))
                    .font(DS.Fonts.status)
                    .foregroundStyle(DS.secondaryLabel)
                TextField(
                    "y0 + A*exp(-x/t)",
                    text: Binding(
                        get: { expr },
                        set: { newExpr in
                            var updated = fit
                            let detected = AnalysisDraft.detectParameters(in: newExpr)
                            updated.model = .custom(expression: newExpr, parameters: detected)
                            draft.spec = .fit(updated)
                        })
                )
                .font(DS.Fonts.status)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)
            }
            HStack(spacing: DS.Space.s) {
                Button(String(localized: "Save as My Function")) {
                    draft.saveCurrentCustomFunction()
                }
                .controlSize(.small)
                if !draft.customFunctions.isEmpty {
                    Menu(String(localized: "My Functions")) {
                        ForEach(draft.customFunctions) { fn in
                            Button(fn.name) {
                                var updated = fit
                                updated.model = .custom(expression: fn.expression, parameters: fn.parameters)
                                draft.customFunctionName = fn.name
                                draft.spec = .fit(updated)
                            }
                        }
                    }
                    .controlSize(.small)
                }
            }
            FitParameterTable(fit: fitBinding, result: draft.lastResult)

        default:
            FitParameterTable(fit: fitBinding, result: draft.lastResult)
        }
    }

    @ViewBuilder
    private func interpolateForm(_ interp: InterpolateSpec) -> some View {
        LabeledRow(String(localized: "Method")) {
            Picker("", selection: Binding(get: { interp.method }, set: { var u = interp; u.method = $0; draft.spec = .interpolate(u) })) {
                Text(String(localized: "Linear")).tag(InterpolateMethod.linear)
                Text(String(localized: "Cubic spline")).tag(InterpolateMethod.cubic)
                Text(String(localized: "Akima")).tag(InterpolateMethod.akima)
            }
            .labelsHidden().controlSize(.small)
        }
        LabeledRow(String(localized: "Points")) {
            TextField("", value: Binding(get: { interp.points }, set: { var u = interp; u.points = max(2, $0); draft.spec = .interpolate(u) }), format: .number)
                .textFieldStyle(.roundedBorder).controlSize(.small)
        }
    }

    @ViewBuilder
    private func integrateForm(_ integ: IntegrateSpec) -> some View {
        LabeledRow(String(localized: "Method")) {
            Picker("", selection: Binding(get: { integ.method }, set: { var u = integ; u.method = $0; draft.spec = .integrate(u) })) {
                Text(String(localized: "Trapezoid")).tag(InterpolateMethod.linear)
                Text(String(localized: "Cubic spline")).tag(InterpolateMethod.cubic)
                Text(String(localized: "Akima")).tag(InterpolateMethod.akima)
            }
            .labelsHidden().controlSize(.small)
        }
    }

    @ViewBuilder
    private func correlateForm(_ corr: CorrelateSpec) -> some View {
        let mode = corr.y == nil ? String(localized: "Autocorrelation") : String(localized: "Cross-correlation")
        Text(mode).font(DS.Fonts.status).foregroundStyle(DS.secondaryLabel)
    }

    @ViewBuilder
    private func convolveForm(_ conv: ConvolveSpec) -> some View {
        LabeledRow(String(localized: "Operation")) {
            Picker("", selection: Binding(get: { conv.operation }, set: { var u = conv; u.operation = $0; draft.spec = .convolve(u) })) {
                Text(String(localized: "Convolve")).tag(ConvolveOperation.convolve)
                Text(String(localized: "Deconvolve")).tag(ConvolveOperation.deconvolve)
            }
            .labelsHidden().controlSize(.small)
        }
    }

    @ViewBuilder
    private func statisticsForm(_ stats: StatisticsSpec) -> some View {
        if stats.kind == .columns || stats.kind == .rows {
            LabeledRow(String(localized: "Kind")) {
                Picker("", selection: Binding(get: { stats.kind }, set: { var u = stats; u.kind = $0; draft.spec = .statistics(u) })) {
                    Text(String(localized: "Columns")).tag(StatisticsKind.columns)
                    Text(String(localized: "Rows")).tag(StatisticsKind.rows)
                }
                .labelsHidden().controlSize(.small)
            }
        } else {
            Text(stats.kind == .quartiles
                 ? String(localized: "Quartiles use linear interpolation between sorted values.")
                 : String(localized: "Only rows with two unmasked, finite values are included."))
                .font(DS.Fonts.status)
                .foregroundStyle(DS.secondaryLabel)
        }
    }
}

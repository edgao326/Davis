import DavisCore
import SwiftUI

/// Parameter table (Value, Fixed, ± Error) and collapsed Options disclosure for
/// fit analyses, matching `docs/mockups/02-analysis.png`.
struct FitParameterTable: View {
    @Binding var fit: FitSpec
    let result: AnalysisResult?
    @State private var showOptions = false

    private var parameterNames: [String] {
        Self.parameterNames(for: fit.model)
    }

    private var formulaText: String {
        Self.formulaText(for: fit.model)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.s) {
            Text(formulaText)
                .font(DS.Fonts.status)
                .foregroundStyle(DS.secondaryLabel)
                .lineLimit(2)

            // Column headers
            HStack(spacing: DS.Space.xs) {
                Text(String(localized: "Parameter"))
                    .frame(width: DS.Size.parameterName, alignment: .leading)
                Text(String(localized: "Value"))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Text(String(localized: "Fixed"))
                    .frame(width: DS.Size.parameterFixed, alignment: .center)
                Text(String(localized: "± Error"))
                    .frame(width: DS.Size.parameterName, alignment: .trailing)
            }
            .font(DS.Fonts.dataMeta)
            .foregroundStyle(DS.secondaryLabel)

            Divider()

            let names = parameterNames
            ForEach(Array(names.enumerated()), id: \.offset) { idx, pName in
                parameterRow(index: idx, name: pName)
            }

            DisclosureGroup(String(localized: "Options"), isExpanded: $showOptions) {
                VStack(alignment: .leading, spacing: DS.Space.s) {
                    LabeledRow(String(localized: "Algorithm")) {
                        Picker("", selection: $fit.algorithm) {
                            Text(String(localized: "Scaled L-M")).tag(FitAlgorithm.scaledLM)
                            Text(String(localized: "Unscaled L-M")).tag(FitAlgorithm.unscaledLM)
                            Text(String(localized: "Nelder-Mead")).tag(FitAlgorithm.nelderMead)
                        }
                        .labelsHidden()
                        .controlSize(.small)
                    }
                    LabeledRow(String(localized: "Tolerance")) {
                        TextField("", value: $fit.tolerance, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.small)
                    }
                    LabeledRow(String(localized: "Max iter.")) {
                        TextField("", value: $fit.maxIterations, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.small)
                    }
                    LabeledRow(String(localized: "Errors")) {
                        Picker("", selection: $fit.errorScaling) {
                            Text(String(localized: "Automatic")).tag(FitErrorScaling.automatic)
                            Text(String(localized: "Scaled")).tag(FitErrorScaling.scaled)
                            Text(String(localized: "Unscaled")).tag(FitErrorScaling.unscaled)
                        }
                        .labelsHidden()
                        .controlSize(.small)
                    }
                }
                .padding(.top, DS.Space.xs)
            }
            .font(DS.Fonts.status)
        }
    }

    private func parameterRow(index: Int, name: String) -> some View {
        let fittedVal = result?.parameters.indices.contains(index) == true ? result?.parameters[index].value : nil
        let fittedErr = result?.parameters.indices.contains(index) == true ? result?.parameters[index].error : nil
        let currentVal = (fit.initial?.indices.contains(index) == true ? fit.initial?[index] : nil) ?? fittedVal ?? 1.0
        let isFixed = fit.fixed.indices.contains(index) ? fit.fixed[index] : false

        return HStack(spacing: DS.Space.xs) {
            Text(name)
                .font(DS.Fonts.status)
                .frame(width: DS.Size.parameterName, alignment: .leading)
                .lineLimit(1)

            TextField(
                "",
                value: Binding(
                    get: { currentVal },
                    set: { newVal in
                        var arr = fit.initial ?? Array(repeating: 1.0, count: parameterNames.count)
                        while arr.count <= index { arr.append(1.0) }
                        arr[index] = newVal
                        fit.initial = arr
                    }),
                format: .number.precision(.significantDigits(4))
            )
            .textFieldStyle(.plain)
            .font(DS.Fonts.status)
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: .infinity)

            Toggle(
                "",
                isOn: Binding(
                    get: { isFixed },
                    set: { flag in
                        var arr = fit.fixed
                        while arr.count <= index { arr.append(false) }
                        arr[index] = flag
                        fit.fixed = arr
                    })
            )
            .labelsHidden()
            .toggleStyle(.checkbox)
            .accessibilityLabel(String(localized: "Fix parameter \(name)"))
            .help(String(localized: "Keep \(name) fixed while fitting"))
            .controlSize(.small)
            .frame(width: DS.Size.parameterFixed)

            Text(fittedErr.map { formatSig($0) } ?? "—")
                .font(DS.Fonts.status)
                .foregroundStyle(DS.secondaryLabel)
                .frame(width: DS.Size.parameterName, alignment: .trailing)
        }
    }

    private func formatSig(_ v: Double) -> String {
        guard v.isFinite else { return "—" }
        return String(format: "%.4g", v).replacingOccurrences(of: "-", with: "\u{2212}")
    }

    static func parameterNames(for model: FitModelSpec) -> [String] {
        switch model {
        case .linear: return ["A", "B"]
        case .polynomial(let order): return (0...order).map { "a\($0)" }
        case .expDecay(let order):
            var names = ["y0"]
            for i in 1...max(1, order) { names += ["A\(i)", "t\(i)"] }
            return names
        case .expGrowth: return ["y0", "A", "t"]
        case .boltzmann: return ["A1", "A2", "x0", "dx"]
        case .gauss: return ["y0", "A", "xc", "w"]
        case .gaussAmp: return ["y0", "A", "xc", "w"]
        case .lorentz: return ["y0", "A", "xc", "w"]
        case .multiGauss(let peaks), .multiLorentz(let peaks):
            var names = ["y0"]
            for i in 1...max(1, peaks) { names += ["A\(i)", "xc\(i)", "w\(i)"] }
            return names
        case .custom(_, let params): return params
        }
    }

    static func formulaText(for model: FitModelSpec) -> String {
        switch model {
        case .linear: return "A·x + B"
        case .polynomial(let order): return "Σ aᵢ·xⁱ (order \(order))"
        case .expDecay(let order):
            return order == 1 ? "y0 + A1·exp(−x/t1)" : "y0 + Σ Aᵢ·exp(−x/tᵢ)"
        case .expGrowth: return "y0 + A·exp(x/t)"
        case .boltzmann: return "A2 + (A1 − A2) / (1 + exp((x − x0)/dx))"
        case .gauss: return "y0 + A·√(2/π)/w · exp(−2((x−xc)/w)²)"
        case .gaussAmp: return "y0 + A·exp(−(x−xc)²/(2w²))"
        case .lorentz: return "y0 + (2A/π)·w / (4(x−xc)² + w²)"
        case .multiGauss(let n): return "y0 + Σ(\(n) Gaussian peaks)"
        case .multiLorentz(let n): return "y0 + Σ(\(n) Lorentzian peaks)"
        case .custom(let expr, _): return expr.isEmpty ? "Enter expression" : expr
        }
    }
}

/// Picker for switching between all built-in SciDAVis fit models and Custom.
struct FitModelPicker: View {
    @Bindable var draft: AnalysisDraft
    let fit: FitSpec

    private enum Choice: String, CaseIterable, Identifiable {
        case linear, polynomial, expDecay1, expDecay2, expDecay3, expGrowth
        case boltzmann, gauss, gaussAmp, lorentz, multiGauss, multiLorentz, custom
        var id: String { rawValue }

        var title: String {
            switch self {
            case .linear: return String(localized: "Linear")
            case .polynomial: return String(localized: "Polynomial")
            case .expDecay1: return String(localized: "Exponential Decay (1st)")
            case .expDecay2: return String(localized: "Exponential Decay (2nd)")
            case .expDecay3: return String(localized: "Exponential Decay (3rd)")
            case .expGrowth: return String(localized: "Exponential Growth")
            case .boltzmann: return String(localized: "Boltzmann (Sigmoidal)")
            case .gauss: return String(localized: "Gaussian")
            case .gaussAmp: return String(localized: "Gaussian (Amplitude)")
            case .lorentz: return String(localized: "Lorentzian")
            case .multiGauss: return String(localized: "Multi-Peak Gaussian")
            case .multiLorentz: return String(localized: "Multi-Peak Lorentzian")
            case .custom: return String(localized: "Custom Expression")
            }
        }

        static func from(_ model: FitModelSpec) -> Choice {
            switch model {
            case .linear: return .linear
            case .polynomial: return .polynomial
            case .expDecay(let o): return o == 2 ? .expDecay2 : (o == 3 ? .expDecay3 : .expDecay1)
            case .expGrowth: return .expGrowth
            case .boltzmann: return .boltzmann
            case .gauss: return .gauss
            case .gaussAmp: return .gaussAmp
            case .lorentz: return .lorentz
            case .multiGauss: return .multiGauss
            case .multiLorentz: return .multiLorentz
            case .custom: return .custom
            }
        }

        func makeModel(preserving current: FitModelSpec) -> FitModelSpec {
            switch self {
            case .linear: return .linear
            case .polynomial:
                if case .polynomial(let order) = current { return .polynomial(order: order) }
                return .polynomial(order: 2)
            case .expDecay1: return .expDecay(order: 1)
            case .expDecay2: return .expDecay(order: 2)
            case .expDecay3: return .expDecay(order: 3)
            case .expGrowth: return .expGrowth
            case .boltzmann: return .boltzmann
            case .gauss: return .gauss
            case .gaussAmp: return .gaussAmp
            case .lorentz: return .lorentz
            case .multiGauss:
                if case .multiGauss(let n) = current { return .multiGauss(peaks: n) }
                if case .multiLorentz(let n) = current { return .multiGauss(peaks: n) }
                return .multiGauss(peaks: 2)
            case .multiLorentz:
                if case .multiLorentz(let n) = current { return .multiLorentz(peaks: n) }
                if case .multiGauss(let n) = current { return .multiLorentz(peaks: n) }
                return .multiLorentz(peaks: 2)
            case .custom:
                if case .custom = current { return current }
                return .custom(expression: "y0 + A*exp(-x/t)", parameters: ["y0", "A", "t"])
            }
        }
    }

    var body: some View {
        LabeledRow(String(localized: "Function")) {
            Picker(
                "",
                selection: Binding(
                    get: { Choice.from(fit.model) },
                    set: { choice in
                        let nextModel = choice.makeModel(preserving: fit.model)
                        guard nextModel != fit.model else { return }
                        var updated = fit
                        updated.model = nextModel
                        updated.initial = nil
                        updated.fixed = []
                        draft.name = nextModel.displayName
                        draft.spec = .fit(updated)
                    })
            ) {
                ForEach(Choice.allCases) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .labelsHidden()
            .controlSize(.small)
        }
    }
}

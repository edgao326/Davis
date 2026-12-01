import DavisCore
import SwiftUI

struct FitResultSummary: View {
    let result: AnalysisResult
    let diagnostics: FitDiagnostics

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.s) {
            if let excluded = diagnostics.excludedRows {
                Text(String(localized: "Converged · \(diagnostics.samples.x.count) used · \(excluded) excluded"))
            } else {
                Text(String(localized: "Converged · \(diagnostics.samples.x.count) used"))
            }
            ForEach(result.parameters, id: \.name) { parameter in
                let interval = diagnostics.intervals.first { $0.parameter == parameter.name }
                VStack(alignment: .leading, spacing: DS.Space.xxs) {
                    Text("\(coefficientLabel(parameter.name)) = \(fitNumber(parameter.value))")
                        .font(DS.Fonts.section)
                        .monospacedDigit()
                    if parameter.error.isFinite {
                        Text(String(localized: "Standard error: \(fitNumber(parameter.error))"))
                    }
                    if let interval, let level = diagnostics.intervalLevel {
                        let confidence = level.formatted(.percent)
                        Text(String(localized: "\(confidence) CI: \(fitNumber(interval.lower)) to \(fitNumber(interval.upper))"))
                    }
                }
                .accessibilityElement(children: .combine)
            }

            Text(uncertaintyNote)
                .foregroundStyle(DS.secondaryLabel)
            Text(weightingLabel)
                .foregroundStyle(DS.secondaryLabel)
            forEachStatistic
            ForEach(diagnostics.warnings, id: \.code) { warning in
                Label(warning.message, systemImage: "exclamationmark.triangle")
            }
            ResidualPreview(samples: diagnostics.samples)
        }
        .font(DS.Fonts.status)
    }

    private func coefficientLabel(_ name: String) -> String {
        guard case .fit(let spec) = result.provenance?.settings, spec.model == .linear else { return name }
        if name == "A" { return String(localized: "Slope (A)") }
        if name == "B" { return String(localized: "Intercept (B)") }
        return name
    }

    private var uncertaintyNote: String {
        if diagnostics.intervals.isEmpty {
            return String(localized: "Confidence intervals are only available for an unweighted line with two free coefficients and estimated residual variance.")
        }
        return String(localized: "These intervals assume independent, normally distributed errors with constant variance.")
    }

    private var weighting: FitWeighting? {
        if let weighting = diagnostics.weighting { return weighting }
        guard case .fit(let spec) = result.provenance?.settings else { return nil }
        return spec.weighting
    }

    private var weightingLabel: String {
        guard let weighting else { return String(localized: "Weighting method not saved") }
        switch weighting {
        case .none: return String(localized: "Weights: equal")
        case .poisson: return String(localized: "Weights: 1/Y for positive counts")
        case .yError: return String(localized: "Weights: 1/σ² from Y error bars")
        case .column(let id):
            let name = result.provenance?.inputs[id]?.name ?? String(localized: "uncertainty column")
            return String(localized: "Weights: 1/σ² from \(name)")
        }
    }

    @ViewBuilder private var forEachStatistic: some View {
        ForEach([
            ("r2", "R²"), ("residualStandardError", String(localized: "Residual standard error")),
            ("chi2", weighting == FitWeighting.none ? String(localized: "Residual sum of squares") : "χ²"),
            ("dof", String(localized: "Degrees of freedom")), ("iterations", String(localized: "Iterations")),
        ], id: \.0) { key, label in
            if let value = result.statistics[key] {
                Text("\(label): \(fitNumber(value))").foregroundStyle(DS.secondaryLabel)
            }
        }
    }
}

private struct ResidualPreview: View {
    let samples: FitDiagnostics.Samples

    var body: some View {
        let xMin = samples.x.min() ?? 0
        let xMax = samples.x.max() ?? 0
        let peak = samples.residuals.map(abs).max() ?? 0
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            Text(String(localized: "Residuals vs X")).font(DS.Fonts.section)
            Text(String(localized: "Observed − fitted · line marks zero"))
                .foregroundStyle(DS.secondaryLabel)
            Canvas { context, size in
                let pad = DS.Space.xs
                let xSpan = xMax - xMin
                let middle = size.height / 2
                var zero = Path()
                zero.move(to: CGPoint(x: pad, y: middle))
                zero.addLine(to: CGPoint(x: size.width - pad, y: middle))
                context.stroke(zero, with: .color(DS.secondaryLabel), lineWidth: DS.Size.hairline)
                var marks = Path()
                for (x, residual) in zip(samples.x, samples.residuals) {
                    let ratio = xSpan.isFinite && xSpan > 0 ? (x - xMin) / xSpan : 0.5
                    let px = pad + ratio * (size.width - 2 * pad)
                    let py = middle - (peak > 0 ? residual / peak : 0) * (middle - pad)
                    marks.addEllipse(in: CGRect(
                        x: px - DS.Space.xxs, y: py - DS.Space.xxs, width: pad, height: pad))
                }
                context.fill(marks, with: .color(DS.label))
            }
            .frame(height: DS.Size.residualPreviewHeight)
            .background(DS.controlBackground)
            .accessibilityHidden(true)
            Text(String(localized: "X: \(fitNumber(xMin)) to \(fitNumber(xMax)) · residuals: \(fitNumber(samples.residuals.min() ?? 0)) to \(fitNumber(samples.residuals.max() ?? 0))"))
                .foregroundStyle(DS.secondaryLabel)
        }
    }
}

func fitNumber(_ value: Double) -> String {
    value.formatted(.number.precision(.significantDigits(1...5)))
        .replacingOccurrences(of: "-", with: "−")
}

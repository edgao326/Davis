import DavisFormula
import DavisNumerics
import Foundation

extension DerivationEngine {
    enum FitRunner {
        static func run(
            _ state: inout ProjectState, _ d: inout Derivation,
            _ s: FitSpec
        ) throws {
            let (model, names, builtin) = try makeModel(s.model)
            let (data, sigma, weights) = try fitData(state, s, names: d.inputNames)
            let fixed = names.indices.map { $0 < s.fixed.count && s.fixed[$0] }
            let freeCount = fixed.filter { !$0 }.count
            let needed = max(2, freeCount + 1)
            guard data.x.count >= needed else {
                throw EditError("The fit needs at least \(needed) usable rows; \(data.x.count) remain after exclusions.")
            }
            switch s.model {
            case .linear where !fixed[0] && !fixed[1] && Set(data.x).count < 2:
                throw EditError("A line needs at least two distinct X values. Choose a different X column or range.")
            case .linear where !fixed[0] && fixed[1] && !data.x.contains(where: { $0 != 0 }):
                throw EditError("The slope cannot be fitted when every X value is zero.")
            case .polynomial where freeCount > Set(data.x).count:
                throw EditError("There are too few distinct X values for this polynomial. Reduce the order or choose a different range.")
            default: break
            }
            let initial =
                s.initial ?? builtin.map {
                    InitialGuess.guess(for: $0, x: data.x, y: data.y, centres: s.centres)
                } ?? [Double](repeating: 1, count: names.count)
            guard initial.count == names.count else {
                throw EditError("Enter an initial value for each parameter.")
            }
            let options = FitOptions(
                algorithm: algorithm(s.algorithm),
                tolerance: s.tolerance,
                maxIterations: s.maxIterations,
                errorScaling: errorScaling(s.errorScaling))
            let outcome = Fitting.fit(
                FitProblem(
                    x: data.x, y: data.y, sigma: sigma, model: model,
                    initial: initial, fixed: fixed),
                options)
            guard outcome.status == .success else {
                if case .failed(let message) = outcome.status, message != "the fit did not converge" {
                    throw EditError(message)
                }
                throw EditError("The fit did not converge. Try different starting values or a simpler model.")
            }
            let samples = samples(data, model: model, parameters: outcome.parameters, weights: weights)
            guard outcome.chi2.isFinite, outcome.parameters.allSatisfy(\.isFinite),
                samples.residuals.allSatisfy(\.isFinite)
            else { throw EditError("The fit produced non-finite values. Check the data and starting values.") }
            let curveX: [Double]
            switch s.curve {
            case .sameX:
                curveX = data.x
            case .uniform(let points):
                let lo = data.x.min() ?? 0
                let hi = data.x.max() ?? 0
                curveX = (0..<max(points, 2)).map {
                    lo + (hi - lo) * Double($0) / Double(max(points - 1, 1))
                }
            }
            let curveY = s.curve == .sameX ? samples.fitted : curveX.map { model.value($0, outcome.parameters) }
            guard curveX.allSatisfy(\.isFinite), curveY.allSatisfy(\.isFinite) else {
                throw EditError("The fitted curve exceeds the numeric range. Try using the input X values for the curve.")
            }
            var columns: [ColumnValues] = [.number(curveX), .number(curveY)]
            if s.residuals {
                columns.append(.number(data.x))
                columns.append(.number(samples.residuals))
            }
            writeOutputs(&state, d.output, columns)

            let yName =
                state.tables[s.input.table]?
                .columns.first(where: { $0.id == s.input.y })?.name ?? "y"
            let parameters = names.indices.map {
                ParameterResult(name: names[$0], value: outcome.parameters[$0],
                    error: fixed[$0] ? .nan : outcome.errors[$0])
            }
            var statistics = [
                "chi2": outcome.chi2, "dof": Double(outcome.dof),
                "chi2PerDof": outcome.chi2 / Double(outcome.dof), "r2": outcome.r2,
                "iterations": Double(outcome.iterations),
            ].filter { $0.value.isFinite }
            if s.weighting == .none {
                statistics["residualStandardError"] = sqrt(outcome.chi2 / Double(outcome.dof))
            }
            d.result = AnalysisResult(
                title: "\(s.model.displayName) of \(yName)",
                parameters: parameters, statistics: statistics,
                message: "converged",
                covariance: outcome.hasCovariance ? outcome.covariance.values : nil,
                fitDiagnostics: diagnostics(
                    spec: s, outcome: outcome, parameters: parameters, samples: samples,
                    excluded: data.consideredRows - samples.x.count))
        }

        static func savedSamples(
            _ result: AnalysisResult, spec: FitSpec, in state: ProjectState, inputNames: [UUID: String]
        ) throws -> FitDiagnostics.Samples {
            if let samples = result.fitDiagnostics?.samples { return samples }
            let (model, names, _) = try makeModel(spec.model)
            let parameters = result.parameters.map(\.value)
            guard parameters.count == names.count, parameters.allSatisfy(\.isFinite) else {
                throw EditError("This fit has no usable coefficients.")
            }
            let (data, _, weights) = try fitData(state, spec, names: inputNames)
            return samples(data, model: model, parameters: parameters, weights: weights)
        }

        private static func samples(
            _ data: CurveData, model: FitModel, parameters: [Double], weights: [Double]
        ) -> FitDiagnostics.Samples {
            let fitted = data.x.map { model.value($0, parameters) }
            return FitDiagnostics.Samples(
                sourceRows: data.sourceRows, x: data.x, observed: data.y, fitted: fitted,
                residuals: zip(data.y, fitted).map { $0 - $1 }, weights: weights)
        }

        private static func algorithm(_ a: FitAlgorithm) -> DavisNumerics.FitAlgorithm {
            switch a {
            case .scaledLM: return .scaledLevenbergMarquardt
            case .unscaledLM: return .unscaledLevenbergMarquardt
            case .nelderMead: return .nelderMead
            }
        }

        private static func errorScaling(_ e: FitErrorScaling) -> ErrorScaling {
            switch e {
            case .automatic: return .automatic
            case .scaled: return .scaled
            case .unscaled: return .unscaled
            }
        }

        private static func fitData(
            _ state: ProjectState, _ s: FitSpec, names: [UUID: String]
        ) throws -> (CurveData, [Double]?, [Double]) {
            var input = s.input
            switch s.weighting {
            case .none, .poisson:
                input.yError = nil
            case .yError:
                guard input.yError != nil else {
                    throw EditError("Assign a Y error column or choose a different weighting.")
                }
            case .column(let id):
                input.yError = id
            }
            let raw = try resolve(state, input, names: names)
            guard s.weighting != .none else {
                return (raw, nil, Array(repeating: 1, count: raw.x.count))
            }
            let sigma = raw.yError ?? raw.y.map { $0 > 0 ? sqrt($0) : .nan }
            var data = CurveData(x: [], y: [], yError: nil, consideredRows: raw.consideredRows)
            var usedSigma: [Double] = []
            var weights: [Double] = []
            for i in sigma.indices {
                guard let weight = Fitting.weight(forSigma: sigma[i]) else { continue }
                data.x.append(raw.x[i])
                data.y.append(raw.y[i])
                data.sourceRows.append(raw.sourceRows[i])
                usedSigma.append(sigma[i])
                weights.append(weight)
            }
            return (data, usedSigma, weights)
        }

        private static func diagnostics(
            spec: FitSpec, outcome: FitOutcome, parameters: [ParameterResult],
            samples: FitDiagnostics.Samples, excluded: Int
        ) -> FitDiagnostics {
            var warnings: [StudyWarning] = []
            if excluded > 0 {
                warnings.append(StudyWarning(code: "fit.excluded", message:
                    "Rows with masks, missing values, or invalid uncertainty were left out."))
            }
            var intervals: [FitDiagnostics.Interval] = []
            if spec.model == .linear, spec.weighting == .none, spec.errorScaling != .unscaled,
                parameters.allSatisfy({ $0.error.isFinite }), outcome.dof > 0
            {
                let critical = Distributions.studentTQuantile(0.975, degreesOfFreedom: Double(outcome.dof))
                intervals = parameters.compactMap { parameter in
                    let halfWidth = critical * parameter.error
                    let lower = parameter.value - halfWidth
                    let upper = parameter.value + halfWidth
                    guard lower.isFinite, upper.isFinite else { return nil }
                    return FitDiagnostics.Interval(parameter: parameter.name, lower: lower, upper: upper)
                }
            }
            if !outcome.hasCovariance && !parameters.isEmpty {
                warnings.append(StudyWarning(code: "fit.covariance", message:
                    "Some coefficients are not independently determined. Standard errors are unavailable."))
            }
            return FitDiagnostics(
                samples: samples, excludedRows: excluded, weighting: spec.weighting, intervals: intervals,
                intervalLevel: intervals.isEmpty ? nil : 0.95, warnings: warnings)
        }

        private static func makeModel(_ spec: FitModelSpec)
            throws -> (FitModel, [String], BuiltinModel?)
        {
            let builtin: BuiltinModel
            switch spec {
            case .linear: builtin = .linear
            case .polynomial(let order): builtin = .polynomial(order: order)
            case .expDecay(let order):
                switch order {
                case 1: builtin = .expDecay1
                case 2: builtin = .expDecay2
                case 3: builtin = .expDecay3
                default: throw EditError("The exponential decay order must be 1 to 3.")
                }
            case .expGrowth: builtin = .expGrowth
            case .boltzmann: builtin = .boltzmann
            case .gauss: builtin = .gauss
            case .gaussAmp: builtin = .gaussAmp
            case .lorentz: builtin = .lorentz
            case .multiGauss(let peaks): builtin = .multiGauss(count: peaks)
            case .multiLorentz(let peaks): builtin = .multiLorentz(count: peaks)
            case .custom(let expression, let parameters):
                let compiled = try Formula(expression)
                let model = FitModel(parameterNames: parameters) { x, p in
                    compiled.evaluate(
                        CustomFitContext(
                            x: x, parameters: p,
                            names: parameters))
                }
                return (model, parameters, nil)
            }
            return (builtin.model(), builtin.parameterNames, builtin)
        }
    }
}

/// A one-point context for custom fit expressions: `x` and parameter names are
/// the only variables.
private struct CustomFitContext: EvaluationContext {
    let x: Double
    let parameters: [Double]
    let names: [String]

    var row: Int { 1 }
    var rowCount: Int { 1 }

    func variable(_ name: String) -> Double? {
        if name == "x" { return x }
        return names.firstIndex(of: name).map { parameters[$0] }
    }

    func column(named: String, row: Int) -> ColumnLookup { .missing }
    func tableColumn(table: String, column: String, row: Int) -> ColumnLookup { .missing }
    func cell(i: Int, j: Int) -> Double { .nan }
}

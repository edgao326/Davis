import DavisFormula
import DavisNumerics
import Foundation

extension DerivationEngine {
    enum FitRunner {
        static func run(
            _ state: inout ProjectState, _ d: inout Derivation,
            _ s: FitSpec
        ) throws {
            let data = try resolve(state, s.input, names: d.inputNames)
            guard data.x.count >= 2 else {
                throw EditError("There is not enough data to fit.")
            }
            let (model, names, builtin) = try makeModel(s.model)
            let initial =
                s.initial ?? builtin.map {
                    InitialGuess.guess(for: $0, x: data.x, y: data.y, centres: s.centres)
                } ?? [Double](repeating: 1, count: names.count)
            let fixed = (0..<initial.count).map { $0 < s.fixed.count ? s.fixed[$0] : false }
            let sigma = try weightingSigma(state, s, data, names: d.inputNames)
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
                if case .failed(let message) = outcome.status { throw EditError(message) }
                throw EditError("The fit did not converge.")
            }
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
            var columns: [ColumnValues] = [
                .number(curveX),
                .number(curveX.map { model.value($0, outcome.parameters) }),
            ]
            if s.residuals {
                columns.append(.number(data.x))
                columns.append(
                    .number(
                        zip(data.y, data.x.map { model.value($0, outcome.parameters) })
                            .map { $0 - $1 }))
            }
            writeOutputs(&state, d.output, columns)

            let yName =
                state.tables[s.input.table]?
                .columns.first(where: { $0.id == s.input.y })?.name ?? "y"
            let chi2PerDof = outcome.dof > 0 ? outcome.chi2 / Double(outcome.dof) : .nan
            d.result = AnalysisResult(
                title: "\(s.model.displayName) of \(yName)",
                parameters: zip(names, zip(outcome.parameters, outcome.errors)).map {
                    ParameterResult(name: $0.0, value: $0.1.0, error: $0.1.1)
                },
                statistics: [
                    "chi2": outcome.chi2, "dof": Double(outcome.dof),
                    "chi2PerDof": chi2PerDof, "r2": outcome.r2,
                    "iterations": Double(outcome.iterations),
                ],
                message: "converged",
                covariance: outcome.covariance.values,
                fitDiagnostics: FitDiagnostics(samples: samples(data, model, outcome.parameters, sigma)))
        }

        private static func samples(
            _ data: CurveData, _ model: FitModel, _ parameters: [Double], _ sigma: [Double]?
        ) -> FitDiagnostics.Samples {
            var samples = FitDiagnostics.Samples(
                sourceRows: [], x: [], observed: [], fitted: [], residuals: [], weights: [])
            for index in data.x.indices {
                let x = data.x[index]
                let observed = data.y[index]
                guard x.isFinite, observed.isFinite else { continue }
                let s = sigma.flatMap { $0.indices.contains(index) ? $0[index] : nil } ?? 1
                guard s.isFinite, s > 0 else { continue }
                let fitted = model.value(x, parameters)
                samples.sourceRows.append(data.sourceRows[index])
                samples.x.append(x)
                samples.observed.append(observed)
                samples.fitted.append(fitted)
                samples.residuals.append(observed - fitted)
                samples.weights.append(1 / (s * s))
            }
            return samples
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

        static func weightingSigma(
            _ state: ProjectState, _ s: FitSpec,
            _ data: CurveData,
            names: [UUID: String]
        ) throws -> [Double]? {
            switch s.weighting {
            case .none:
                return nil
            case .yError:
                return data.yError
            case .poisson:
                return data.y.map { sqrt(Swift.abs($0)) }
            case .column(let id):
                let column = try numeric(state, table: s.input.table, column: id, names: names)
                var sigma: [Double] = []
                var used = 0
                for row in column.indices where !column[row].isNaN {
                    if used < data.x.count { sigma.append(column[row]) }
                    used += 1
                }
                return sigma
            }
        }

        static func makeModel(_ spec: FitModelSpec)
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

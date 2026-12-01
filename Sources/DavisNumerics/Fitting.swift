import Foundation

public enum ErrorScaling {
    case automatic
    case scaled
    case unscaled
}

public enum FitAlgorithm {
    case scaledLevenbergMarquardt
    case unscaledLevenbergMarquardt
    case nelderMead
}

public enum FitStatus: Equatable {
    case success
    case failed(String)
}

public struct FitProblem {
    public var x: [Double]
    public var y: [Double]
    public var sigma: [Double]?
    public var model: FitModel
    public var initial: [Double]
    public var fixed: [Bool]

    public init(x: [Double], y: [Double], sigma: [Double]? = nil, model: FitModel,
                initial: [Double], fixed: [Bool]? = nil) {
        self.x = x
        self.y = y
        self.sigma = sigma
        self.model = model
        self.initial = initial
        self.fixed = fixed ?? [Bool](repeating: false, count: initial.count)
    }
}

public struct FitModel {
    public var parameterNames: [String]
    public var gradient: ((_ x: Double, _ p: [Double]) -> [Double])?
    public var value: (_ x: Double, _ p: [Double]) -> Double

    public init(parameterNames: [String], gradient: ((Double, [Double]) -> [Double])? = nil,
                value: @escaping (_ x: Double, _ p: [Double]) -> Double) {
        self.parameterNames = parameterNames
        self.gradient = gradient
        self.value = value
    }
}

public struct FitOptions {
    public var algorithm: FitAlgorithm
    public var tolerance = 1e-4
    public var maxIterations = 1000
    public var errorScaling: ErrorScaling = .automatic

    public init(algorithm: FitAlgorithm = .scaledLevenbergMarquardt, tolerance: Double = 1e-4,
                maxIterations: Int = 1000, errorScaling: ErrorScaling = .automatic) {
        self.algorithm = algorithm
        self.tolerance = tolerance
        self.maxIterations = maxIterations
        self.errorScaling = errorScaling
    }
}

public struct FitOutcome {
    public var parameters: [Double]
    public var errors: [Double]
    public var covariance: Matrix2D
    public var chi2: Double
    public var dof: Int
    public var r2: Double
    public var iterations: Int
    public var status: FitStatus
    public var hasCovariance: Bool

    public init(parameters: [Double], errors: [Double], covariance: Matrix2D, chi2: Double,
                dof: Int, r2: Double, iterations: Int, status: FitStatus, hasCovariance: Bool = true) {
        self.parameters = parameters
        self.errors = errors
        self.covariance = covariance
        self.chi2 = chi2
        self.dof = dof
        self.r2 = r2
        self.iterations = iterations
        self.status = status
        self.hasCovariance = hasCovariance
    }
}

public enum Fitting {
    public static func fit(_ problem: FitProblem, _ options: FitOptions) -> FitOutcome {
        if let sigma = problem.sigma, sigma.count != problem.x.count {
            return failure(parameters: problem.initial, message: "uncertainties must match the input rows")
        }
        switch options.algorithm {
        case .scaledLevenbergMarquardt:
            return LevenbergMarquardt.fit(problem, options, scaled: true)
        case .unscaledLevenbergMarquardt:
            return LevenbergMarquardt.fit(problem, options, scaled: false)
        case .nelderMead:
            return NelderMead.fit(problem, options)
        }
    }

    public static func polynomial(x: [Double], y: [Double], sigma: [Double]?, order: Int,
                                  errorScaling: ErrorScaling) -> FitOutcome {
        guard x.count == y.count, order >= 0, x.count > order else {
            return failure(parameters: [], message: "invalid polynomial fit input")
        }
        var design = Matrix2D(rows: x.count, columns: order + 1)
        for row in 0..<x.count {
            var power = 1.0
            for column in 0...order {
                design[row, column] = power
                power *= x[row]
            }
        }
        let weights = sigma?.map { 1 / ($0 * $0) }
        let result = LinearAlgebra.leastSquares(design: design, y: y, weights: weights)
        guard !result.coefficients.isEmpty, result.dof > 0 else {
            return failure(parameters: result.coefficients, message: "invalid polynomial fit input")
        }
        let scaleErrors: Bool
        switch errorScaling {
        case .automatic: scaleErrors = sigma == nil
        case .scaled: scaleErrors = true
        case .unscaled: scaleErrors = false
        }
        let factor = scaleErrors ? sqrt(result.chi2 / Double(result.dof)) : 1
        var errors = [Double](repeating: 0, count: result.coefficients.count)
        for index in errors.indices {
            errors[index] = sqrt(max(0, result.covariance[index, index])) * factor
        }
        return FitOutcome(parameters: result.coefficients, errors: errors, covariance: result.covariance,
                          chi2: result.chi2, dof: result.dof, r2: rSquared(y: y, weights: weights, chi2: result.chi2),
                          iterations: 1, status: .success)
    }

    static func failure(parameters: [Double], message: String) -> FitOutcome {
        FitOutcome(parameters: parameters, errors: [], covariance: Matrix2D(rows: 0, columns: 0),
                   chi2: .nan, dof: 0, r2: .nan, iterations: 0, status: .failed(message), hasCovariance: false)
    }

    public static func weight(forSigma sigma: Double) -> Double? {
        guard sigma.isFinite, sigma > 0 else { return nil }
        let weight = 1 / (sigma * sigma)
        return weight.isFinite && weight > 0 ? weight : nil
    }

    static func rSquared(y: [Double], weights: [Double]?, chi2: Double) -> Double {
        let w = weights ?? [Double](repeating: 1, count: y.count)
        let weightSum = w.reduce(0, +)
        guard weightSum != 0 else { return .nan }
        let mean = zip(w, y).reduce(0.0) { $0 + $1.0 * $1.1 } / weightSum
        let total = zip(w, y).reduce(0.0) { partial, pair in
            let d = pair.1 - mean
            return partial + pair.0 * d * d
        }
        return total == 0 ? .nan : 1 - chi2 / total
    }
}

struct PreparedFit {
    var x: [Double]
    var y: [Double]
    var weights: [Double]
    var free: [Int]
}

enum FitMath {
    static func prepare(_ problem: FitProblem) -> PreparedFit {
        var x: [Double] = []
        var y: [Double] = []
        var weights: [Double] = []
        let count = min(problem.x.count, problem.y.count)
        for index in 0..<count {
            let xv = problem.x[index]
            let yv = problem.y[index]
            guard xv.isFinite, yv.isFinite else { continue }
            var weight = 1.0
            if let sigma = problem.sigma {
                guard let inverseVariance = Fitting.weight(forSigma: sigma[index]) else { continue }
                weight = inverseVariance
            }
            x.append(xv)
            y.append(yv)
            weights.append(weight)
        }
        var free: [Int] = []
        for index in problem.initial.indices {
            if index >= problem.fixed.count || !problem.fixed[index] { free.append(index) }
        }
        return PreparedFit(x: x, y: y, weights: weights, free: free)
    }

    static func insufficientFailure(_ problem: FitProblem, _ prepared: PreparedFit) -> FitOutcome? {
        let needed = prepared.free.count + 1
        if prepared.x.count < needed {
            return Fitting.failure(parameters: problem.initial, message: "needs at least \(needed) points")
        }
        return nil
    }

    static func chi2(model: FitModel, x: [Double], y: [Double], weights: [Double], parameters: [Double]) -> Double {
        var total = 0.0
        for index in x.indices {
            let residual = y[index] - model.value(x[index], parameters)
            if !residual.isFinite { return .infinity }
            total += weights[index] * residual * residual
        }
        return total
    }

    static func jacobian(model: FitModel, x: [Double], parameters: [Double], free: [Int]) -> Matrix2D {
        var result = Matrix2D(rows: x.count, columns: free.count)
        if let gradient = model.gradient {
            for row in x.indices {
                let values = gradient(x[row], parameters)
                for (column, index) in free.enumerated() {
                    result[row, column] = values[index]
                }
            }
            return result
        }
        for (column, parameterIndex) in free.enumerated() {
            let step = 1e-6 * max(abs(parameters[parameterIndex]), 1e-6)
            var plus = parameters
            var minus = parameters
            plus[parameterIndex] += step
            minus[parameterIndex] -= step
            for row in x.indices {
                result[row, column] = (model.value(x[row], plus) - model.value(x[row], minus)) / (2 * step)
            }
        }
        return result
    }

    static func normalEquations(model: FitModel, prepared: PreparedFit, parameters: [Double])
        -> (jacobian: Matrix2D, matrix: Matrix2D, vector: [Double], chi2: Double) {
        let jacobian = self.jacobian(model: model, x: prepared.x, parameters: parameters, free: prepared.free)
        let count = prepared.free.count
        var matrix = Matrix2D(rows: count, columns: count)
        var vector = [Double](repeating: 0, count: count)
        var chi2 = 0.0
        for row in prepared.x.indices {
            let residual = prepared.y[row] - model.value(prepared.x[row], parameters)
            let weight = prepared.weights[row]
            chi2 += weight * residual * residual
            for column in 0..<count {
                vector[column] += jacobian[row, column] * weight * residual
                for other in 0..<count {
                    matrix[column, other] += jacobian[row, column] * weight * jacobian[row, other]
                }
            }
        }
        return (jacobian, matrix, vector, chi2)
    }

    static func outcome(problem: FitProblem, prepared: PreparedFit, parameters: [Double],
                        iterations: Int, status: FitStatus, errorScaling: ErrorScaling) -> FitOutcome {
        let chi2 = self.chi2(model: problem.model, x: prepared.x, y: prepared.y,
                             weights: prepared.weights, parameters: parameters)
        let equations = normalEquations(model: problem.model, prepared: prepared, parameters: parameters)
        let freeCount = prepared.free.count
        var covariance = Matrix2D(rows: problem.initial.count, columns: problem.initial.count)
        let inverse = LinearAlgebra.inverse(equations.matrix)
        let hasCovariance = inverse.map { matrix in
            matrix.values.allSatisfy(\.isFinite) && (0..<freeCount).allSatisfy { matrix[$0, $0] >= 0 }
        } ?? false
        if let inverse, hasCovariance {
            for row in 0..<freeCount {
                for column in 0..<freeCount {
                    covariance[prepared.free[row], prepared.free[column]] = inverse[row, column]
                }
            }
        }
        let dof = prepared.x.count - freeCount
        let scaleErrors: Bool
        switch errorScaling {
        case .automatic: scaleErrors = problem.sigma == nil
        case .scaled: scaleErrors = true
        case .unscaled: scaleErrors = false
        }
        let factor = scaleErrors && dof > 0 ? sqrt(chi2 / Double(dof)) : 1
        var errors = [Double](repeating: 0, count: problem.initial.count)
        for index in prepared.free {
            errors[index] = hasCovariance ? sqrt(covariance[index, index]) * factor : .nan
        }
        return FitOutcome(parameters: parameters, errors: errors, covariance: covariance,
                          chi2: chi2, dof: dof,
                          r2: Fitting.rSquared(y: prepared.y, weights: prepared.weights, chi2: chi2),
                          iterations: iterations, status: status, hasCovariance: hasCovariance)
    }
}

enum LevenbergMarquardt {
    static func fit(_ problem: FitProblem, _ options: FitOptions, scaled: Bool) -> FitOutcome {
        let prepared = FitMath.prepare(problem)
        if let failure = FitMath.insufficientFailure(problem, prepared) { return failure }
        var parameters = problem.initial
        var chi2 = FitMath.chi2(model: problem.model, x: prepared.x, y: prepared.y,
                                weights: prepared.weights, parameters: parameters)
        guard chi2.isFinite else {
            return Fitting.failure(parameters: parameters, message: "the initial parameters do not evaluate to numbers")
        }
        var lambda = 1e-3
        var iterations = 0
        var converged = false

        while iterations < options.maxIterations {
            iterations += 1
            let equations = FitMath.normalEquations(model: problem.model, prepared: prepared, parameters: parameters)
            let count = prepared.free.count
            var damped = equations.matrix
            for index in 0..<count {
                damped[index, index] += lambda * (scaled ? max(abs(equations.matrix[index, index]), 1e-300) : 1)
            }
            guard let step = LinearAlgebra.solve(damped, equations.vector) else {
                lambda *= 10
                if lambda > 1e12 {
                    return FitMath.outcome(problem: problem, prepared: prepared, parameters: parameters,
                                           iterations: iterations, status: .failed("the fit did not converge"),
                                           errorScaling: options.errorScaling)
                }
                continue
            }
            var trial = parameters
            for (index, parameterIndex) in prepared.free.enumerated() {
                trial[parameterIndex] += step[index]
            }
            let trialChi2 = FitMath.chi2(model: problem.model, x: prepared.x, y: prepared.y,
                                         weights: prepared.weights, parameters: trial)
            if trialChi2.isFinite && trialChi2 <= chi2 {
                let chiChange = abs(chi2 - trialChi2) / max(abs(chi2), 1e-300)
                var parameterChange = 0.0
                for (index, parameterIndex) in prepared.free.enumerated() {
                    parameterChange = max(parameterChange, abs(step[index]) / max(abs(parameters[parameterIndex]), 1e-12))
                }
                parameters = trial
                chi2 = trialChi2
                lambda /= 10
                if chiChange < options.tolerance && parameterChange < options.tolerance {
                    converged = true
                    break
                }
            } else {
                lambda *= 10
                if lambda > 1e12 {
                    return FitMath.outcome(problem: problem, prepared: prepared, parameters: parameters,
                                           iterations: iterations, status: .failed("the fit did not converge"),
                                           errorScaling: options.errorScaling)
                }
            }
        }
        let status: FitStatus = converged ? .success : .failed("the fit did not converge")
        return FitMath.outcome(problem: problem, prepared: prepared, parameters: parameters,
                               iterations: iterations, status: status, errorScaling: options.errorScaling)
    }
}

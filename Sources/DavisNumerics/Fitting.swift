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
    public var value: (_ x: Double, _ p: [Double]) -> Double

    public init(parameterNames: [String], value: @escaping (_ x: Double, _ p: [Double]) -> Double) {
        self.parameterNames = parameterNames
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

    public init(parameters: [Double], errors: [Double], covariance: Matrix2D, chi2: Double,
                dof: Int, r2: Double, iterations: Int, status: FitStatus) {
        self.parameters = parameters
        self.errors = errors
        self.covariance = covariance
        self.chi2 = chi2
        self.dof = dof
        self.r2 = r2
        self.iterations = iterations
        self.status = status
    }
}

public enum Fitting {
    public static func fit(_ problem: FitProblem, _ options: FitOptions) -> FitOutcome {
        LevenbergMarquardt.fit(problem, options)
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
                   chi2: .nan, dof: 0, r2: .nan, iterations: 0, status: .failed(message))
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

enum LevenbergMarquardt {
    static func fit(_ problem: FitProblem, _ options: FitOptions) -> FitOutcome {
        Fitting.failure(parameters: problem.initial, message: "nonlinear fitting is not implemented yet")
    }
}

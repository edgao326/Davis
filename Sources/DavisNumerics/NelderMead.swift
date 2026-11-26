import Foundation

public enum NelderMead {
    public static func fit(_ problem: FitProblem, _ options: FitOptions) -> FitOutcome {
        let prepared = FitMath.prepare(problem)
        if let failure = FitMath.insufficientFailure(problem, prepared) { return failure }
        let dimension = prepared.free.count
        var base: [Double] = prepared.free.map { problem.initial[$0] }
        var simplex: [[Double]] = [base]
        for dimensionIndex in 0..<dimension {
            var vertex = base
            let step = vertex[dimensionIndex] == 0 ? 0.1 : 0.1 * abs(vertex[dimensionIndex])
            vertex[dimensionIndex] += step
            simplex.append(vertex)
        }

        func fullParameters(_ freeValues: [Double]) -> [Double] {
            var result = problem.initial
            for (index, parameterIndex) in prepared.free.enumerated() { result[parameterIndex] = freeValues[index] }
            return result
        }
        func value(_ freeValues: [Double]) -> Double {
            FitMath.chi2(model: problem.model, x: prepared.x, y: prepared.y,
                         weights: prepared.weights, parameters: fullParameters(freeValues))
        }

        var values = simplex.map { value($0) }
        var evaluations = values.count
        let maximumEvaluations = max(1, options.maxIterations * 100)

        while evaluations < maximumEvaluations {
            let order = simplex.indices.sorted { values[$0] < values[$1] }
            simplex = order.map { simplex[$0] }
            values = order.map { values[$0] }
            let best = values[0]
            let worst = values[dimension]
            let spread = worst - best
            let threshold = max(options.tolerance * options.tolerance, 1e-15) * max(best, 1e-300)
            if spread <= threshold { break }

            var centroid = [Double](repeating: 0, count: dimension)
            for vertexIndex in 0..<dimension {
                for coordinate in 0..<dimension { centroid[coordinate] += simplex[vertexIndex][coordinate] }
            }
            for coordinate in 0..<dimension { centroid[coordinate] /= Double(dimension) }

            func point(_ factor: Double, from vertex: [Double]) -> [Double] {
                var result = [Double](repeating: 0, count: dimension)
                for coordinate in 0..<dimension {
                    result[coordinate] = centroid[coordinate] + factor * (vertex[coordinate] - centroid[coordinate])
                }
                return result
            }

            let reflected = point(-1, from: simplex[dimension])
            let reflectedValue = value(reflected)
            evaluations += 1
            if reflectedValue < values[0] {
                let expanded = point(-2, from: simplex[dimension])
                let expandedValue = value(expanded)
                evaluations += 1
                if expandedValue < reflectedValue {
                    simplex[dimension] = expanded
                    values[dimension] = expandedValue
                } else {
                    simplex[dimension] = reflected
                    values[dimension] = reflectedValue
                }
            } else if reflectedValue < values[dimension - 1] {
                simplex[dimension] = reflected
                values[dimension] = reflectedValue
            } else {
                var contracted: [Double]
                var accepted = false
                if reflectedValue < worst {
                    contracted = point(-0.5, from: reflected)
                } else {
                    contracted = point(0.5, from: simplex[dimension])
                }
                let contractedValue = value(contracted)
                evaluations += 1
                if reflectedValue < worst {
                    accepted = contractedValue <= reflectedValue
                } else {
                    accepted = contractedValue < worst
                }
                if accepted {
                    simplex[dimension] = contracted
                    values[dimension] = contractedValue
                } else {
                    for vertexIndex in 1...dimension {
                        for coordinate in 0..<dimension {
                            simplex[vertexIndex][coordinate] = simplex[0][coordinate]
                                + 0.5 * (simplex[vertexIndex][coordinate] - simplex[0][coordinate])
                        }
                        values[vertexIndex] = value(simplex[vertexIndex])
                        evaluations += 1
                        if evaluations >= maximumEvaluations { break }
                    }
                }
            }
            base = simplex[0]
        }

        let order = simplex.indices.sorted { values[$0] < values[$1] }
        let bestFree = simplex[order[0]]
        let parameters = fullParameters(bestFree)
        let status: FitStatus = evaluations < maximumEvaluations ? .success : .failed("the fit did not converge")
        return FitMath.outcome(problem: problem, prepared: prepared, parameters: parameters,
                               iterations: evaluations, status: status, errorScaling: options.errorScaling)
    }
}

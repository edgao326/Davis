import Foundation

public struct LeastSquaresResult: Equatable {
    public var coefficients: [Double]
    public var covariance: Matrix2D
    public var chi2: Double
    public var dof: Int
}

public enum LinearAlgebra {
    public static func leastSquares(design: Matrix2D, y: [Double], weights: [Double]?) -> LeastSquaresResult {
        let m = design.rows
        let n = design.columns
        guard m >= n, y.count == m, n > 0 else {
            return LeastSquaresResult(coefficients: [], covariance: Matrix2D(rows: 0, columns: 0), chi2: .nan, dof: 0)
        }
        let w = weights ?? [Double](repeating: 1, count: m)
        guard w.count == m else {
            return LeastSquaresResult(coefficients: [], covariance: Matrix2D(rows: 0, columns: 0), chi2: .nan, dof: 0)
        }

        var a = design
        var rhs = y
        for row in 0..<m {
            let scale = sqrt(w[row])
            rhs[row] *= scale
            for column in 0..<n { a[row, column] *= scale }
        }

        for k in 0..<n {
            let length = m - k
            var v = [Double](repeating: 0, count: length)
            var normSquared = 0.0
            for row in k..<m {
                let value = a[row, k]
                v[row - k] = value
                normSquared += value * value
            }
            let norm = sqrt(normSquared)
            if norm == 0 { continue }
            v[0] += copysign(norm, v[0])
            let vSquared = v.reduce(0) { $0 + $1 * $1 }
            if vSquared == 0 { continue }
            let beta = 2 / vSquared
            for column in k..<n {
                var dot = 0.0
                for row in k..<m { dot += v[row - k] * a[row, column] }
                let factor = beta * dot
                for row in k..<m { a[row, column] -= factor * v[row - k] }
            }
            var dot = 0.0
            for row in k..<m { dot += v[row - k] * rhs[row] }
            let factor = beta * dot
            for row in k..<m { rhs[row] -= factor * v[row - k] }
        }

        var coefficients = [Double](repeating: 0, count: n)
        var singular = false
        for row in stride(from: n - 1, through: 0, by: -1) {
            var sum = rhs[row]
            if row + 1 < n {
                for column in (row + 1)..<n { sum -= a[row, column] * coefficients[column] }
            }
            let pivot = a[row, row]
            if pivot == 0 || !pivot.isFinite { singular = true; break }
            coefficients[row] = sum / pivot
        }
        if singular {
            return LeastSquaresResult(coefficients: [], covariance: Matrix2D(rows: 0, columns: 0), chi2: .nan, dof: m - n)
        }

        var inverseR = Matrix2D(rows: n, columns: n)
        for column in 0..<n {
            for row in stride(from: n - 1, through: 0, by: -1) {
                var sum = row == column ? 1.0 : 0.0
                if row + 1 < n {
                    for k in (row + 1)..<n { sum -= a[row, k] * inverseR[k, column] }
                }
                inverseR[row, column] = sum / a[row, row]
            }
        }
        var covariance = Matrix2D(rows: n, columns: n)
        for row in 0..<n {
            for column in 0..<n {
                var sum = 0.0
                for k in 0..<n { sum += inverseR[row, k] * inverseR[column, k] }
                covariance[row, column] = sum
            }
        }

        var chi2 = 0.0
        for row in 0..<m {
            var fitted = 0.0
            for column in 0..<n { fitted += design[row, column] * coefficients[column] }
            let residual = y[row] - fitted
            chi2 += w[row] * residual * residual
        }
        return LeastSquaresResult(coefficients: coefficients, covariance: covariance, chi2: chi2, dof: m - n)
    }

    public static func solve(_ input: Matrix2D, _ b: [Double]) -> [Double]? {
        let n = input.rows
        guard input.columns == n, b.count == n else { return nil }
        var a = input
        var x = b
        for column in 0..<n {
            var pivot = column
            var largest = abs(a[column, column])
            if column + 1 < n {
                for row in (column + 1)..<n {
                    let magnitude = abs(a[row, column])
                    if magnitude > largest { largest = magnitude; pivot = row }
                }
            }
            if largest == 0 { return nil }
            if pivot != column {
                for k in column..<n {
                    let temporary = a[column, k]
                    a[column, k] = a[pivot, k]
                    a[pivot, k] = temporary
                }
                x.swapAt(column, pivot)
            }
            if column + 1 < n {
                for row in (column + 1)..<n {
                    let factor = a[row, column] / a[column, column]
                    a[row, column] = 0
                    if column + 1 < n {
                        for k in (column + 1)..<n { a[row, k] -= factor * a[column, k] }
                    }
                    x[row] -= factor * x[column]
                }
            }
        }
        for row in stride(from: n - 1, through: 0, by: -1) {
            var sum = x[row]
            if row + 1 < n {
                for column in (row + 1)..<n { sum -= a[row, column] * x[column] }
            }
            if a[row, row] == 0 { return nil }
            x[row] = sum / a[row, row]
        }
        return x
    }

    public static func inverse(_ input: Matrix2D) -> Matrix2D? {
        let n = input.rows
        guard input.columns == n else { return nil }
        var columns: [[Double]] = []
        for column in 0..<n {
            var unit = [Double](repeating: 0, count: n)
            unit[column] = 1
            guard let solved = solve(input, unit) else { return nil }
            columns.append(solved)
        }
        var result = Matrix2D(rows: n, columns: n)
        for row in 0..<n {
            for column in 0..<n { result[row, column] = columns[column][row] }
        }
        return result
    }

    public static func determinant(_ input: Matrix2D) -> Double {
        let n = input.rows
        guard input.columns == n else { return .nan }
        var a = input
        var sign = 1.0
        var result = 1.0
        for column in 0..<n {
            var pivot = column
            var largest = abs(a[column, column])
            if column + 1 < n {
                for row in (column + 1)..<n {
                    let magnitude = abs(a[row, column])
                    if magnitude > largest { largest = magnitude; pivot = row }
                }
            }
            if largest == 0 { return 0 }
            if pivot != column {
                for k in column..<n {
                    let temporary = a[column, k]
                    a[column, k] = a[pivot, k]
                    a[pivot, k] = temporary
                }
                sign = -sign
            }
            let pivotValue = a[column, column]
            result *= pivotValue
            if column + 1 < n {
                for row in (column + 1)..<n {
                    let factor = a[row, column] / pivotValue
                    if column + 1 < n {
                        for k in (column + 1)..<n { a[row, k] -= factor * a[column, k] }
                    }
                }
            }
        }
        return sign * result
    }
}

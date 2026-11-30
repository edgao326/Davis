import Foundation

public enum Smoothing {
    public static func savitzkyGolay(_ y: [Double], left: Int, right: Int, order: Int) -> [Double] {
        let n = y.count
        guard left >= 0, left < n, right >= 0, right < n - left else { return y }
        let window = left + right + 1
        guard order >= 0, window > order else { return y }
        var output = [Double](repeating: 0, count: n)
        var centreCoefficients: [Double]?
        for index in 0..<n {
            let at: Int
            let start: Int
            if index < left {
                at = index - left
                start = 0
            } else if index > n - 1 - right {
                let centre = n - 1 - right
                at = index - centre
                start = n - window
            } else {
                at = 0
                start = index - left
            }
            let coefficients: [Double]
            if at == 0 {
                if centreCoefficients == nil {
                    centreCoefficients = savitzkyGolayCoefficients(left: left, right: right, order: order, at: 0)
                }
                coefficients = centreCoefficients ?? []
            } else {
                coefficients = savitzkyGolayCoefficients(left: left, right: right, order: order, at: at)
            }
            var value = 0.0
            for offset in 0..<window { value += coefficients[offset] * y[start + offset] }
            output[index] = value
        }
        return output
    }

    public static func movingAverage(_ y: [Double], points: Int) -> [Double] {
        let n = y.count
        guard n > 0, points > 0 else { return y }
        let adjustedPoints = points % 2 == 0 ? points + 1 : points
        let half = adjustedPoints / 2
        var output = [Double](repeating: 0, count: n)
        for index in 0..<n {
            let k = min(half, index, n - 1 - index)
            var sum = 0.0
            for item in (index - k)...(index + k) { sum += y[item] }
            output[index] = sum / Double(2 * k + 1)
        }
        return output
    }

    public static func fft(_ y: [Double], dt: Double, points: Int) -> [Double] {
        guard points > 0 else { return y }
        return Spectrum.filter(y, dt: dt, kind: .lowPass, f1: 1.0 / (Double(points) * dt), keepDC: true)
    }

    static func savitzkyGolayCoefficients(left: Int, right: Int, order: Int, at: Int) -> [Double] {
        let window = left + right + 1
        var design = Matrix2D(rows: window, columns: order + 1)
        for row in 0..<window {
            let position = Double(row - left)
            var power = 1.0
            for column in 0...order {
                design[row, column] = power
                power *= position
            }
        }
        let leastSquares = LinearAlgebra.leastSquares(
            design: design,
            y: [Double](repeating: 0, count: window),
            weights: nil
        )
        var evaluation = [Double](repeating: 0, count: order + 1)
        var power = 1.0
        for column in 0...order {
            evaluation[column] = power
            power *= Double(at)
        }
        var coefficients = [Double](repeating: 0, count: window)
        for row in 0..<window {
            var value = 0.0
            for column in 0...order {
                var inner = 0.0
                for pivot in 0...order {
                    inner += leastSquares.covariance[column, pivot] * design[row, pivot]
                }
                value += evaluation[column] * inner
            }
            coefficients[row] = value
        }
        return coefficients
    }
}

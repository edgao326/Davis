import Foundation

public enum InterpolationMethod {
    case linear
    case cubicNatural
    case akima
}

public struct Interpolant {
    private let x: [Double]
    private let y: [Double]
    private let method: InterpolationMethod
    private var a: [Double] = []
    private var b: [Double] = []
    private var c: [Double] = []
    private var d: [Double] = []

    public init?(x: [Double], y: [Double], method: InterpolationMethod) {
        guard x.count == y.count, x.count >= 2 else { return nil }
        for index in 1..<x.count where x[index] <= x[index - 1] { return nil }
        self.x = x
        self.y = y
        self.method = method
        buildCoefficients()
    }

    public func value(at query: Double) -> Double {
        guard query >= x[0], query <= x[x.count - 1], let segment = segmentIndex(for: query) else { return .nan }
        let u = query - x[segment]
        return a[segment] + b[segment] * u + c[segment] * u * u + d[segment] * u * u * u
    }

    public func integral(from lower: Double, to upper: Double) -> Double {
        if lower == upper { return 0 }
        let sign = lower < upper ? 1.0 : -1.0
        let lo = min(lower, upper)
        let hi = max(lower, upper)
        guard lo >= x[0], hi <= x[x.count - 1] else { return .nan }
        var total = 0.0
        var position = lo
        while position < hi {
            guard let segment = segmentIndex(for: position) else { return .nan }
            let segmentEnd = x[segment + 1]
            let end = min(hi, segmentEnd)
            total += antiderivative(segment: segment, at: end) - antiderivative(segment: segment, at: position)
            position = end
        }
        return sign * total
    }

    private func antiderivative(segment: Int, at point: Double) -> Double {
        let u = point - x[segment]
        return a[segment] * u + b[segment] * u * u / 2 + c[segment] * pow(u, 3) / 3 + d[segment] * pow(u, 4) / 4
    }

    private func segmentIndex(for query: Double) -> Int? {
        if query == x[x.count - 1] { return x.count - 2 }
        var low = 0
        var high = x.count - 2
        while low <= high {
            let middle = (low + high) / 2
            if query < x[middle] {
                high = middle - 1
            } else if query >= x[middle + 1] {
                low = middle + 1
            } else {
                return middle
            }
        }
        return nil
    }

    private mutating func buildCoefficients() {
        let count = x.count - 1
        a = [Double](repeating: 0, count: count)
        b = [Double](repeating: 0, count: count)
        c = [Double](repeating: 0, count: count)
        d = [Double](repeating: 0, count: count)
        switch method {
        case .linear:
            for segment in 0..<count {
                let h = x[segment + 1] - x[segment]
                a[segment] = y[segment]
                b[segment] = (y[segment + 1] - y[segment]) / h
            }
        case .cubicNatural:
            buildNaturalCubic(count: count)
        case .akima:
            buildAkima(count: count)
        }
    }

    private mutating func buildNaturalCubic(count: Int) {
        let n = x.count
        var second = [Double](repeating: 0, count: n)
        if n > 2 {
            var lower = [Double](repeating: 0, count: n - 2)
            var diagonal = [Double](repeating: 0, count: n - 2)
            var upper = [Double](repeating: 0, count: n - 2)
            var rhs = [Double](repeating: 0, count: n - 2)
            for row in 0..<(n - 2) {
                let i = row + 1
                let left = x[i] - x[i - 1]
                let right = x[i + 1] - x[i]
                lower[row] = left
                diagonal[row] = 2 * (left + right)
                upper[row] = right
                rhs[row] = 6 * ((y[i + 1] - y[i]) / right - (y[i] - y[i - 1]) / left)
            }
            let solved = solveTridiagonal(lower: lower, diagonal: diagonal, upper: upper, rhs: rhs)
            for index in solved.indices { second[index + 1] = solved[index] }
        }
        for segment in 0..<count {
            let h = x[segment + 1] - x[segment]
            let slope = (y[segment + 1] - y[segment]) / h
            a[segment] = y[segment]
            b[segment] = slope - h * (2 * second[segment] + second[segment + 1]) / 6
            c[segment] = second[segment] / 2
            d[segment] = (second[segment + 1] - second[segment]) / (6 * h)
        }
    }

    private mutating func buildAkima(count: Int) {
        let n = x.count
        var slopes = [Double](repeating: 0, count: n + 3)
        for segment in 0..<count {
            slopes[segment + 2] = (y[segment + 1] - y[segment]) / (x[segment + 1] - x[segment])
        }
        func slope(_ index: Int) -> Double { slopes[index + 2] }
        func setSlope(_ index: Int, _ value: Double) { slopes[index + 2] = value }
        setSlope(-1, 2 * slope(0) - slope(1))
        setSlope(-2, 2 * slope(-1) - slope(0))
        setSlope(n - 1, 2 * slope(n - 2) - slope(n - 3))
        setSlope(n, 2 * slope(n - 1) - slope(n - 2))

        var derivatives = [Double](repeating: 0, count: n)
        for point in 0..<n {
            let w1 = abs(slope(point + 1) - slope(point))
            let w2 = abs(slope(point - 1) - slope(point - 2))
            if w1 + w2 == 0 {
                derivatives[point] = (slope(point - 1) + slope(point)) / 2
            } else {
                derivatives[point] = (w1 * slope(point - 1) + w2 * slope(point)) / (w1 + w2)
            }
        }

        for segment in 0..<count {
            let h = x[segment + 1] - x[segment]
            let slopeValue = (y[segment + 1] - y[segment]) / h
            a[segment] = y[segment]
            b[segment] = derivatives[segment]
            c[segment] = (3 * slopeValue - 2 * derivatives[segment] - derivatives[segment + 1]) / h
            d[segment] = (derivatives[segment] + derivatives[segment + 1] - 2 * slopeValue) / (h * h)
        }
    }

    private func solveTridiagonal(lower: [Double], diagonal: [Double], upper: [Double], rhs: [Double]) -> [Double] {
        let n = diagonal.count
        var c = upper
        var d = rhs
        var result = [Double](repeating: 0, count: n)
        if n == 0 { return result }
        c[0] /= diagonal[0]
        d[0] /= diagonal[0]
        if n > 1 {
            for i in 1..<n {
                let denominator = diagonal[i] - lower[i] * c[i - 1]
                c[i] = i == n - 1 ? 0 : c[i] / denominator
                d[i] = (d[i] - lower[i] * d[i - 1]) / denominator
            }
        }
        result[n - 1] = d[n - 1]
        if n > 1 {
            for i in stride(from: n - 2, through: 0, by: -1) {
                result[i] = d[i] - c[i] * result[i + 1]
            }
        }
        return result
    }
}

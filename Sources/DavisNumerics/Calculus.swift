import Foundation

public enum Calculus {
    public static func differentiate(x: [Double], y: [Double]) -> [Double] {
        let n = min(x.count, y.count)
        guard n > 1 else { return [Double](repeating: .nan, count: n) }
        var secants = [Double](repeating: 0, count: n - 1)
        for index in 0..<(n - 1) {
            secants[index] = (y[index + 1] - y[index]) / (x[index + 1] - x[index])
        }
        var output = [Double](repeating: 0, count: n)
        output[0] = secants[0]
        output[n - 1] = secants[n - 2]
        if n > 2 {
            for index in 1..<(n - 1) {
                output[index] = 0.5 * (secants[index - 1] + secants[index])
            }
        }
        return output
    }

    public static func trapezoid(x: [Double], y: [Double]) -> Double {
        let n = min(x.count, y.count)
        guard n > 1 else { return 0 }
        var total = 0.0
        for index in 0..<(n - 1) {
            total += (x[index + 1] - x[index]) * (y[index] + y[index + 1]) / 2
        }
        return total
    }
}

import Foundation

public enum Signal {
    public static func convolveFull(_ signal: [Double], _ response: [Double]) -> [Double] {
        guard !signal.isEmpty, !response.isEmpty else { return [] }
        var output = [Double](repeating: 0, count: signal.count + response.count - 1)
        for (i, s) in signal.enumerated() {
            for (j, r) in response.enumerated() {
                output[i + j] += s * r
            }
        }
        return output
    }

    public static func convolveSame(_ signal: [Double], _ response: [Double]) -> [Double] {
        guard !signal.isEmpty, !response.isEmpty else { return [] }
        let full = convolveFull(signal, response)
        let start = (response.count - 1) / 2
        return Array(full[start..<(start + signal.count)])
    }

    public static func deconvolve(_ convolution: [Double], _ response: [Double]) -> [Double] {
        guard convolution.count >= response.count, !response.isEmpty, response[0] != 0 else { return [] }
        let count = convolution.count - response.count + 1
        var output = [Double](repeating: 0, count: count)
        for index in 0..<count {
            var value = convolution[index]
            if index > 0 {
                for previous in 0..<index {
                    let responseIndex = index - previous
                    if responseIndex < response.count {
                        value -= output[previous] * response[responseIndex]
                    }
                }
            }
            output[index] = value / response[0]
        }
        return output
    }

    public static func correlate(_ x: [Double], _ y: [Double]) -> (lags: [Int], values: [Double]) {
        guard !x.isEmpty, !y.isEmpty else { return ([], []) }
        var lags: [Int] = []
        var values: [Double] = []
        for lag in (-(y.count - 1))..<x.count {
            var sum = 0.0
            for n in 0..<y.count {
                let xIndex = n + lag
                if xIndex >= 0 && xIndex < x.count {
                    sum += x[xIndex] * y[n]
                }
            }
            lags.append(lag)
            values.append(sum)
        }
        return (lags, values)
    }
}

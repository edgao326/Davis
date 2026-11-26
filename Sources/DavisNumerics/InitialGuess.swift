import Foundation

public enum InitialGuess {
    public static func guess(for model: BuiltinModel, x inputX: [Double], y inputY: [Double], centres: [Double]? = nil) -> [Double] {
        let pairs = zip(inputX, inputY).filter { $0.0.isFinite && $0.1.isFinite }.sorted { $0.0 < $1.0 }
        let x = pairs.map { $0.0 }
        let y = pairs.map { $0.1 }
        guard !x.isEmpty, !y.isEmpty else {
            return [Double](repeating: 0, count: model.parameterNames.count)
        }
        switch model {
        case .linear:
            return [1, 0]
        case .polynomial(let order):
            return [Double](repeating: 0, count: order + 1)
        case .expGrowth:
            return exponentialGrowthGuess(x: x, y: y)
        case .expDecay1:
            return exponentialDecayGuess(x: x, y: y)
        case .expDecay2:
            let base = exponentialDecayGuess(x: x, y: y)
            return [base[0], base[1] / 2, base[2] / 2, base[1] / 2, 2 * base[2]]
        case .expDecay3:
            let base = exponentialDecayGuess(x: x, y: y)
            return [base[0], base[1] / 3, base[2] / 3, base[1] / 3, base[2], base[1] / 3, 3 * base[2]]
        case .boltzmann:
            return boltzmannGuess(x: x, y: y)
        case .gauss, .gaussAmp, .lorentz:
            return peakGuess(x: x, y: y, model: model)
        case .multiGauss(let count):
            return multiPeakGuess(x: x, y: y, count: count, lorentz: false, centres: centres)
        case .multiLorentz(let count):
            return multiPeakGuess(x: x, y: y, count: count, lorentz: true, centres: centres)
        }
    }

    private static func exponentialDecayGuess(x: [Double], y: [Double]) -> [Double] {
        let y0 = y[y.count - 1]
        let target = abs(y[0] - y0) / exp(1.0)
        var crossing: Double?
        for index in 1..<x.count {
            let before = abs(y[index - 1] - y0)
            let after = abs(y[index] - y0)
            if after <= target {
                crossing = interpolatedCrossing(x0: x[index - 1], y0: before, x1: x[index], y1: after, level: target)
                break
            }
        }
        var t = (crossing.map { $0 - x[0] }) ?? ((x[x.count - 1] - x[0]) / 3)
        if !(t > 0) { t = (x[x.count - 1] - x[0]) / 3 }
        let amplitude = (y[0] - y0) * exp(x[0] / t)
        return [y0, amplitude, t]
    }

    private static func exponentialGrowthGuess(x: [Double], y: [Double]) -> [Double] {
        let y0 = y[0]
        let target = abs(y[y.count - 1] - y0) / exp(1.0)
        var crossing: Double?
        for index in x.indices where abs(y[index] - y0) <= target {
            crossing = x[index]
        }
        var t = crossing.map { x[x.count - 1] - $0 } ?? ((x[x.count - 1] - x[0]) / 3)
        if !(t > 0) { t = (x[x.count - 1] - x[0]) / 3 }
        let amplitude = (y[y.count - 1] - y0) * exp(-x[x.count - 1] / t)
        return [y0, amplitude, t]
    }

    private static func boltzmannGuess(x: [Double], y: [Double]) -> [Double] {
        let a1 = y[0]
        let a2 = y[y.count - 1]
        let middle = (a1 + a2) / 2
        var centre = x[x.count / 2]
        for index in 1..<x.count where (y[index - 1] - middle) * (y[index] - middle) <= 0 {
            centre = x[index]
            break
        }
        return [a1, a2, centre, (x[x.count - 1] - x[0]) / 10]
    }

    private static func peakGuess(x: [Double], y: [Double], model: BuiltinModel) -> [Double] {
        let median = Statistics.summary(y).median
        guard let minY = y.min(), let maxY = y.max(),
              let minIndex = y.firstIndex(of: minY), let maxIndex = y.firstIndex(of: maxY) else {
            return [Double](repeating: 0, count: model.parameterNames.count)
        }
        let upward = maxY - median >= median - minY
        let extremeIndex = upward ? maxIndex : minIndex
        let extreme = y[extremeIndex]
        let offset = upward ? minY : maxY
        let height = extreme - offset
        let width = peakWidth(x: x, y: y, peakIndex: extremeIndex, offset: offset, height: height)
        switch model {
        case .gauss:
            let w = width / sqrt(2 * log(2))
            return [offset, height * w * sqrt(Double.pi / 2), x[extremeIndex], w]
        case .gaussAmp:
            return [offset, height, x[extremeIndex], width / (2 * sqrt(2 * log(2)))]
        case .lorentz:
            return [offset, height * Double.pi * width / 2, x[extremeIndex], width]
        default:
            return []
        }
    }

    private static func multiPeakGuess(x: [Double], y: [Double], count: Int, lorentz: Bool, centres: [Double]?) -> [Double] {
        let span = x[x.count - 1] - x[0]
        let width = span / (4 * Double(count))
        let offset = y.min() ?? 0
        let chosenCentres = centres ?? findPeakCentres(x: x, y: y, count: count)
        var result = [offset]
        for centre in chosenCentres.sorted().prefix(count) {
            let nearest = nearestIndex(to: centre, in: x)
            let height = y[nearest] - offset
            if lorentz {
                result += [height * Double.pi * width / 2, centre, width]
            } else {
                let w = width / sqrt(2 * log(2))
                result += [height * w * sqrt(Double.pi / 2), centre, w]
            }
        }
        while result.count < 1 + 3 * count { result.append(0) }
        return result
    }

    private static func findPeakCentres(x: [Double], y: [Double], count: Int) -> [Double] {
        guard count > 0, x.count > 2 else { return [] }
        let smoothed = Smoothing.movingAverage(y, points: 5)
        let span = x[x.count - 1] - x[0]
        let separation = span / (4 * Double(count))
        var candidates: [(x: Double, value: Double)] = []
        for index in 1..<(x.count - 1) where smoothed[index] >= smoothed[index - 1] && smoothed[index] >= smoothed[index + 1] {
            candidates.append((x[index], smoothed[index]))
        }
        candidates.sort { $0.value > $1.value }
        var chosen: [(x: Double, value: Double)] = []
        for candidate in candidates {
            if chosen.allSatisfy({ abs($0.x - candidate.x) >= separation }) {
                chosen.append(candidate)
                if chosen.count == count { break }
            }
        }
        return chosen.map { $0.x }
    }

    private static func peakWidth(x: [Double], y: [Double], peakIndex: Int, offset: Double, height: Double) -> Double {
        let span = x[x.count - 1] - x[0]
        let level = offset + height / 2
        var left = x[0]
        var right = x[x.count - 1]
        if peakIndex > 0 {
            for index in stride(from: peakIndex, through: 1, by: -1) {
                let a = y[index - 1] - level
                let b = y[index] - level
                if a == 0 { left = x[index - 1]; break }
                if a * b < 0 {
                    left = interpolatedCrossing(x0: x[index - 1], y0: y[index - 1], x1: x[index], y1: y[index], level: level)
                    break
                }
            }
        }
        if peakIndex + 1 < x.count {
            for index in peakIndex..<(x.count - 1) {
                let a = y[index] - level
                let b = y[index + 1] - level
                if b == 0 { right = x[index + 1]; break }
                if a * b < 0 {
                    right = interpolatedCrossing(x0: x[index], y0: y[index], x1: x[index + 1], y1: y[index + 1], level: level)
                    break
                }
            }
        }
        let width = right - left
        return width > 0 ? width : span / 5
    }

    private static func interpolatedCrossing(x0: Double, y0: Double, x1: Double, y1: Double, level: Double) -> Double {
        guard y1 != y0 else { return x1 }
        return x0 + (level - y0) * (x1 - x0) / (y1 - y0)
    }

    private static func nearestIndex(to value: Double, in x: [Double]) -> Int {
        var best = 0
        var distance = Double.infinity
        for (index, item) in x.enumerated() {
            let current = abs(item - value)
            if current < distance { distance = current; best = index }
        }
        return best
    }
}

import Foundation

public enum FilterKind {
    case lowPass
    case highPass
    case bandPass
    case bandBlock
}

public enum Spectrum {
    public static func filter(_ y: [Double], dt: Double, kind: FilterKind,
                              f1: Double, f2: Double? = nil, keepDC: Bool = true) -> [Double] {
        let n = y.count
        guard n > 0, dt > 0 else { return [] }
        let transformed = FFT.transform(re: y, im: [Double](repeating: 0, count: n), inverse: false)
        var outR = transformed.re
        var outI = transformed.im
        for bin in 0..<n {
            let frequency = frequencyMagnitude(bin: bin, count: n, dt: dt)
            var keep: Bool
            switch kind {
            case .lowPass:
                keep = frequency <= f1
            case .highPass:
                keep = frequency >= f1
            case .bandPass:
                keep = frequency >= f1 && frequency <= (f2 ?? f1)
            case .bandBlock:
                keep = !(frequency >= f1 && frequency <= (f2 ?? f1))
            }
            if bin == 0 && (kind == .highPass || kind == .bandPass) {
                keep = keepDC
            }
            if !keep {
                outR[bin] = 0
                outI[bin] = 0
            }
        }
        return FFT.transform(re: outR, im: outI, inverse: true).re
    }

    public static func frequencyMagnitude(bin: Int, count: Int, dt: Double) -> Double {
        let signed = bin <= count / 2 ? bin : bin - count
        return abs(Double(signed) / (Double(count) * dt))
    }
}

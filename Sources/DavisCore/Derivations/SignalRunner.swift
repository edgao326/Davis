import DavisNumerics
import Foundation

extension DerivationEngine {
    enum SignalRunner {
        static func fft(_ state: inout ProjectState, _ d: inout Derivation, _ s: FFTSpec) throws {
            let range = DataRange(
                table: s.table, x: s.x, y: s.real, yError: s.imaginary, rows: s.scope?.rows,
                xMin: s.scope?.xMin, xMax: s.scope?.xMax)
            let data = try resolve(state, range, names: d.inputNames, rowSelection: s.scope?.selection)
            let automaticX = s.interval == nil ? data.x : data.sourceRows.map(Double.init)
            let automaticInterval = try samplingInterval(automaticX)
            let dt = s.interval ?? automaticInterval
            guard dt.isFinite, dt > 0, (0.5 / dt).isFinite, (Double(data.x.count) * dt).isFinite else {
                throw EditError("Enter a finite, positive sample interval.")
            }
            let out = FFT.transform(
                re: data.y, im: data.yError ?? Array(repeating: 0, count: data.y.count), inverse: s.inverse)
            let n = out.re.count
            let first = s.shift ? n - n / 2 : 0
            let indices = Array(first..<n) + Array(0..<first)
            let frequency = indices.map { i in
                let bin = s.shift && i >= first ? i - n : i
                return Double(bin) / (Double(n) * dt)
            }
            let real = indices.map { out.re[$0] }
            let imaginary = indices.map { out.im[$0] }
            var amplitudes = zip(real, imaginary).map { re, im in
                let squared = re * re + im * im
                return squared.isNormal ? squared.squareRoot() : hypot(re, im)
            }
            let phases = zip(real, imaginary).map { atan2($1, $0) * 180 / .pi }
            guard amplitudes.allSatisfy(\.isFinite) else {
                throw EditError("The transformed signal exceeds the numeric range. Rescale the signal and try again.")
            }
            if s.normalize, let peak = amplitudes.max(), peak > 0 {
                amplitudes = amplitudes.map { $0 / peak }
            }
            writeOutputs(&state, d.output, [
                .number(frequency), .number(real), .number(imaginary), .number(amplitudes), .number(phases),
            ])
            d.result = result(d.name, message: s.inverse ? "Inverse transform" : "Frequency spectrum",
                data: data, interval: dt)
        }

        static func filter(_ state: inout ProjectState, _ d: inout Derivation, _ s: FFTFilterSpec) throws {
            let data = try samples(state, input: s.input, names: d.inputNames)
            let dt = try samplingInterval(data.x)
            let nyquist = 0.5 / dt
            guard s.f1.isFinite, s.f1 >= 0, s.f1 <= nyquist else {
                throw EditError("Choose a cutoff from 0 to \(String(format: "%.5g", nyquist)) cycles per X unit.")
            }
            if s.kind == .bandPass || s.kind == .bandBlock {
                guard let upper = s.f2, upper.isFinite, upper > s.f1, upper <= nyquist else {
                    throw EditError("Set the upper cutoff above the lower cutoff and at or below \(String(format: "%.5g", nyquist)).")
                }
            }
            let kind: FilterKind
            let method: String
            switch s.kind {
            case .low: kind = .lowPass; method = "Low-pass filter"
            case .high: kind = .highPass; method = "High-pass filter"
            case .bandPass: kind = .bandPass; method = "Band-pass filter"
            case .bandBlock: kind = .bandBlock; method = "Band-block filter"
            }
            let filtered = Spectrum.filter(data.y, dt: dt, kind: kind, f1: s.f1, f2: s.f2, keepDC: s.keepDC)
            try writeSignal(&state, output: d.output, data: data, values: filtered)
            d.result = result(d.name, message: method, data: data, interval: dt)
        }

        static func smooth(_ state: inout ProjectState, _ d: inout Derivation, _ s: SmoothSpec) throws {
            let data = try samples(state, input: s.input, names: d.inputNames)
            guard data.x.count >= 2 else { throw EditError("Smoothing needs at least two usable samples.") }
            let values: [Double]
            let method: String
            var interval: Double?
            switch s.method {
            case .savitzkyGolay(let left, let right, let order):
                guard left >= 0, left < data.x.count, right >= 0, right < data.x.count - left,
                    order >= 0, order < left + right + 1
                else { throw EditError("Reduce the window to fit the usable rows and keep the polynomial order below the window size.") }
                values = Smoothing.savitzkyGolay(data.y, left: left, right: right, order: order)
                method = "Savitzky-Golay, window \(left + right + 1), order \(order)"
            case .movingAverage(let points):
                guard points > 0 else { throw EditError("Enter a positive window size.") }
                values = Smoothing.movingAverage(data.y, points: points)
                method = "Moving average, \(points) points"
            case .fft(let points):
                guard points > 0 else { throw EditError("Enter a positive window size.") }
                let dt = try samplingInterval(data.x)
                interval = dt
                values = Smoothing.fft(data.y, dt: dt, points: points)
                method = "FFT smoothing, \(points) points"
            }
            try writeSignal(&state, output: d.output, data: data, values: values)
            d.result = result(d.name, message: method, data: data, interval: interval)
        }

        private static func samples(_ state: ProjectState, input: DataRange, names: [UUID: String]) throws -> CurveData {
            var range = input
            range.yError = nil
            return try resolve(state, range, names: names)
        }

        private static func writeSignal(
            _ state: inout ProjectState, output: OutputTarget, data: CurveData, values: [Double]
        ) throws {
            guard values.allSatisfy(\.isFinite) else {
                throw EditError("The output exceeds the numeric range. Rescale the signal and try again.")
            }
            writeOutputs(&state, output, [.number(data.x), .number(values)])
        }

        private static func samplingInterval(_ x: [Double]) throws -> Double {
            guard x.count >= 2 else { throw EditError("Frequency analysis needs at least two usable samples.") }
            let interval = (x[x.count - 1] - x[0]) / Double(x.count - 1)
            let tolerance = abs(interval) * 1e-6
            guard interval.isFinite, interval > 0, (0.5 / interval).isFinite,
                zip(x.dropFirst(), x).allSatisfy({ later, prior in
                    later > prior && abs((later - prior) - interval) <= max(tolerance, 4 * max(later.ulp, prior.ulp))
                })
            else {
                throw EditError("Samples are not evenly spaced. Select a continuous, evenly spaced range without gaps or resample the signal.")
            }
            return interval
        }

        private static func result(_ title: String, message: String, data: CurveData, interval: Double?) -> AnalysisResult {
            var statistics = [
                "usedRows": Double(data.x.count), "excludedRows": Double(data.consideredRows - data.x.count),
            ]
            if let interval {
                statistics["samplingInterval"] = interval
                statistics["nyquist"] = 0.5 / interval
            }
            return AnalysisResult(title: title, statistics: statistics, message: message)
        }
    }
}

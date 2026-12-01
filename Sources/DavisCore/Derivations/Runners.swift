import DavisFormula
import DavisNumerics
import Foundation

extension DerivationEngine {
    static func evaluate(_ state: inout ProjectState, _ d: inout Derivation) throws -> DerivationSpec {
        switch d.spec {
        case .columnFormula(let s):
            try runColumnFormula(&state, s)
        case .matrixFormula(let s):
            try runMatrixFormula(&state, s)
        case .fit(let s):
            try FitRunner.run(&state, &d, s)
        case .statistics(let s):
            try runStatistics(&state, &d, s)
        case .fft(let s):
            try runFFT(&state, &d, s)
        case .fftFilter(let s):
            try runFFTFilter(&state, &d, s)
        case .smooth(let s):
            try runSmooth(&state, &d, s)
        case .interpolate(let s):
            try runInterpolate(&state, &d, s)
        case .integrate(let s):
            try runIntegrate(&state, &d, s)
        case .differentiate(let s):
            let data = try resolve(state, s.input, names: d.inputNames)
            writeOutputs(
                &state, d.output,
                [
                    .number(data.x),
                    .number(Calculus.differentiate(x: data.x, y: data.y)),
                ])
        case .correlate(let s):
            try runCorrelate(&state, &d, s)
        case .convolve(let s):
            try runConvolve(&state, &d, s)
        case .frequencyCount(let s):
            try runFrequencyCount(&state, &d, s)
        case .study(let s):
            return .study(try runStudy(state, &d, s))
        }
        return d.spec
    }

    private static func runColumnFormula(
        _ state: inout ProjectState,
        _ s: ColumnFormulaSpec
    ) throws {
        guard let table = state.tables[s.table],
            let ci = table.columns.firstIndex(where: { $0.id == s.column })
        else {
            throw EditError("The formula column no longer exists.")
        }
        let formula = try Formula(s.expression)
        for ref in formula.references {
            if case .column(let name) = ref,
                !table.columns.contains(where: { $0.name == name })
            {
                throw EditError("Column '\(name)' no longer exists.")
            }
        }
        try formula.validate(
            CoreFormulaContext(
                state: state, table: s.table, matrix: nil,
                row: 1, column: 0, rowCount: table.rowCount))
        var values: [Double] = []
        for row in 0..<table.rowCount {
            values.append(
                formula.evaluate(
                    CoreFormulaContext(
                        state: state, table: s.table, matrix: nil,
                        row: row + 1, column: 0, rowCount: table.rowCount)))
        }
        state.tables[s.table]?.columns[ci].values = .number(values)
        state.tables[s.table]?.columns[ci].revision += 1
    }

    private static func runMatrixFormula(
        _ state: inout ProjectState,
        _ s: MatrixFormulaSpec
    ) throws {
        guard var matrix = state.matrices[s.matrix] else {
            throw EditError("The matrix no longer exists.")
        }
        guard Matrix.cellCount(rows: matrix.rows, columns: matrix.columns) == matrix.values.count else {
            throw EditError("Matrix data does not match its dimensions.")
        }
        let formula = try Formula(s.expression)
        for row in 0..<matrix.rows {
            for column in 0..<matrix.columns {
                matrix.values[row * matrix.columns + column] = formula.evaluate(
                    CoreFormulaContext(
                        state: state, table: UUID(), matrix: s.matrix,
                        row: row + 1, column: column + 1, rowCount: matrix.rows))
            }
        }
        matrix.formula = s.expression
        matrix.revision += 1
        state.matrices[s.matrix] = matrix
    }

    private static func runStatistics(
        _ state: inout ProjectState, _ d: inout Derivation,
        _ s: StatisticsSpec
    ) throws {
        guard let table = state.tables[s.table] else {
            throw EditError("The input table no longer exists.")
        }
        switch s.kind {
        case .columns:
            var names: [String] = []
            var numbers: [[Double]] = []
            for id in s.columns {
                let values = try numeric(
                    state, table: s.table, column: id,
                    names: d.inputNames)
                let column = table.columns.first { $0.id == id }
                let usable = values.enumerated().map { offset, value -> Double in
                    guard s.rows?.contains(offset) ?? true,
                        column?.masked.contains(offset) != true, value.isFinite
                    else { return .nan }
                    return value
                }
                let q = Statistics.summary(usable)
                names.append(column?.name ?? "?")
                numbers.append([
                    Double(q.n), q.mean, q.sd, q.variance, q.se, q.sum,
                    q.min, Double(q.iMin), q.max, Double(q.iMax), q.median,
                ])
            }
            writeOutputs(
                &state, d.output,
                [.text(names)] + transpose(numbers).map { .number($0) })
            let params: [ParameterResult]
            var stats: [String: Double] = [:]
            if names.count == 1, let row = numbers.first {
                params = [
                    ParameterResult(name: "mean", value: row[1], error: row[4]),
                    ParameterResult(name: "sd", value: row[2], error: .nan),
                    ParameterResult(name: "median", value: row[10], error: .nan),
                    ParameterResult(name: "sum", value: row[5], error: .nan),
                ]
                stats = ["n": row[0], "min": row[6], "max": row[8]]
            } else {
                params = zip(names, numbers).map { name, row in
                    ParameterResult(name: name, value: row[1], error: row[4])
                }
                stats = ["columns": Double(names.count)]
            }
            let title =
                names.count == 1
                ? "Column statistics of \(table.name).\(names[0])"
                : "Column statistics of \(table.name)"
            d.result = AnalysisResult(title: title, parameters: params, statistics: stats)
        case .rows:
            let arrays = try s.columns.map { id in
                let values = try numeric(state, table: s.table, column: id, names: d.inputNames)
                let mask = table.columns.first(where: { $0.id == id })?.masked ?? RowSet()
                return (values, mask)
            }
            var rowIndex: [Double] = []
            var numbers: [[Double]] = []
            for row in 0..<table.rowCount {
                if let rows = s.rows, !rows.contains(row) { continue }
                let values = arrays.compactMap { values, mask -> Double? in
                    guard values.indices.contains(row), !mask.contains(row), values[row].isFinite
                    else { return nil }
                    return values[row]
                }
                guard !values.isEmpty else { continue }
                let q = Statistics.summary(values)
                rowIndex.append(Double(row + 1))
                numbers.append([Double(q.n), q.mean, q.sd, q.variance, q.sum, q.min, q.max])
            }
            writeOutputs(
                &state, d.output,
                [.number(rowIndex)] + transpose(numbers).map { .number($0) })
            d.result = AnalysisResult(
                title: "Row statistics of \(table.name)",
                statistics: ["rows": Double(rowIndex.count)])
        case .quartiles:
            try runQuartiles(&state, &d, s, table: table)
        case .pearson, .spearman:
            try runCoefficient(&state, &d, s, table: table)
        }
    }

    private static func runFFT(
        _ state: inout ProjectState, _ d: inout Derivation,
        _ s: FFTSpec
    ) throws {
        let re = try numeric(state, table: s.table, column: s.real, names: d.inputNames)
            .filter { !$0.isNaN }
        let im =
            try s.imaginary.map {
                try numeric(state, table: s.table, column: $0, names: d.inputNames)
            } ?? [Double](repeating: 0, count: re.count)
        guard !re.isEmpty else { throw EditError("The input column is empty.") }
        let dt = try samplingInterval(state, s)
        let out = FFT.transform(re: re, im: Array(im.prefix(re.count)), inverse: s.inverse)
        let n = out.re.count
        var x = (0..<n).map { Double($0) / (Double(n) * dt) }
        var amplitudes = (0..<n).map { (out.re[$0] * out.re[$0] + out.im[$0] * out.im[$0]).squareRoot() }
        var phases = (0..<n).map { atan2(out.im[$0], out.re[$0]) * 180 / .pi }
        var real = out.re
        var imaginary = out.im
        if s.normalize, let peak = amplitudes.max(), peak > 0 {
            amplitudes = amplitudes.map { $0 / peak }
        }
        if s.shift {
            let half = n / 2
            x = Array(x[half...]) + x[0..<half].map { $0 - 1 / dt }
            real = Array(real[half...]) + real[0..<half]
            imaginary = Array(imaginary[half...]) + imaginary[0..<half]
            amplitudes = Array(amplitudes[half...]) + amplitudes[0..<half]
            phases = Array(phases[half...]) + phases[0..<half]
        }
        writeOutputs(
            &state, d.output,
            [
                .number(x), .number(real), .number(imaginary),
                .number(amplitudes), .number(phases),
            ])
    }

    private static func samplingInterval(_ state: ProjectState, _ s: FFTSpec) throws -> Double {
        if let interval = s.interval { return interval }
        if let xID = s.x {
            let x = try numeric(state, table: s.table, column: xID, names: [:])
            if x.count > 1 { return x[1] - x[0] }
        }
        return 1
    }

    private static func runFFTFilter(
        _ state: inout ProjectState, _ d: inout Derivation,
        _ s: FFTFilterSpec
    ) throws {
        let data = try resolve(state, s.input, names: d.inputNames)
        let dt = data.x.count > 1 ? data.x[1] - data.x[0] : 1
        let kind: FilterKind
        switch s.kind {
        case .low: kind = .lowPass
        case .high: kind = .highPass
        case .bandPass: kind = .bandPass
        case .bandBlock: kind = .bandBlock
        }
        let filtered = Spectrum.filter(
            data.y, dt: dt, kind: kind, f1: s.f1, f2: s.f2,
            keepDC: s.keepDC)
        writeOutputs(&state, d.output, [.number(data.x), .number(filtered)])
        d.result = AnalysisResult(
            title: d.name,
            message: "\(s.kind.rawValue) filter, f1 \(s.f1)")
    }

    private static func runSmooth(
        _ state: inout ProjectState, _ d: inout Derivation,
        _ s: SmoothSpec
    ) throws {
        let data = try resolve(state, s.input, names: d.inputNames)
        let out: [Double]
        let description: String
        switch s.method {
        case .savitzkyGolay(let left, let right, let order):
            out = Smoothing.savitzkyGolay(data.y, left: left, right: right, order: order)
            description = "Savitzky-Golay, window \(left + right + 1), order \(order)"
        case .movingAverage(let points):
            out = Smoothing.movingAverage(data.y, points: points)
            description = "Moving average, \(points) points"
        case .fft(let points):
            out = Smoothing.fft(
                data.y, dt: data.x.count > 1 ? data.x[1] - data.x[0] : 1,
                points: points)
            description = "FFT smooth, \(points) points"
        }
        writeOutputs(&state, d.output, [.number(data.x), .number(out)])
        d.result = AnalysisResult(title: d.name, message: description)
    }

    private static func runInterpolate(
        _ state: inout ProjectState, _ d: inout Derivation,
        _ s: InterpolateSpec
    ) throws {
        let data = try resolve(state, s.input, names: d.inputNames)
        let method: InterpolationMethod
        switch s.method {
        case .linear: method = .linear
        case .cubic: method = .cubicNatural
        case .akima: method = .akima
        }
        guard let interpolant = Interpolant(x: data.x, y: data.y, method: method) else {
            throw EditError("The data cannot be interpolated.")
        }
        guard s.points > 0 else { throw EditError("The number of points must be positive.") }
        let xs = (0..<s.points).map {
            s.from + (s.to - s.from) * Double($0) / Double(max(s.points - 1, 1))
        }
        writeOutputs(
            &state, d.output,
            [.number(xs), .number(xs.map { interpolant.value(at: $0) })])
    }

    private static func runIntegrate(
        _ state: inout ProjectState, _ d: inout Derivation,
        _ s: IntegrateSpec
    ) throws {
        let data = try resolve(state, s.input, names: d.inputNames)
        let method: InterpolationMethod
        switch s.method {
        case .linear: method = .linear
        case .cubic: method = .cubicNatural
        case .akima: method = .akima
        }
        guard let interpolant = Interpolant(x: data.x, y: data.y, method: method) else {
            throw EditError("The data cannot be integrated.")
        }
        let from = s.from ?? data.x.first ?? 0
        let to = s.to ?? data.x.last ?? 0
        var running: [Double] = []
        var area = 0.0
        var previous = from
        for x in data.x where x >= from && x <= to {
            area += interpolant.integral(from: previous, to: x)
            previous = x
            running.append(area)
        }
        if to > previous { area += interpolant.integral(from: previous, to: to) }
        let xs = data.x.filter { $0 >= from && $0 <= to }
        var xMax = xs.first ?? from
        var yMax = running.first ?? 0
        for (x, v) in zip(xs, running) where v > yMax {
            xMax = x
            yMax = v
        }
        writeOutputs(&state, d.output, [.number(xs), .number(running)])
        d.result = AnalysisResult(
            title: d.name,
            statistics: ["area": area, "xMax": xMax, "yMax": yMax],
            message: "Area \(area)")
    }

    private static func runCorrelate(
        _ state: inout ProjectState, _ d: inout Derivation,
        _ s: CorrelateSpec
    ) throws {
        let x = try numeric(state, table: s.table, column: s.x, names: d.inputNames)
            .filter { !$0.isNaN }
        let y =
            try s.y.map {
                try numeric(state, table: s.table, column: $0, names: d.inputNames).filter { !$0.isNaN }
            } ?? x
        let out = Signal.correlate(x, y)
        writeOutputs(
            &state, d.output,
            [.number(out.lags.map { Double($0) }), .number(out.values)])
        var stats = ["n": Double(out.values.count)]
        if let peak = out.values.indices.max(by: { out.values[$0] < out.values[$1] }) {
            stats["peakLag"] = Double(out.lags[peak])
            stats["peak"] = out.values[peak]
        }
        d.result = AnalysisResult(title: d.name, statistics: stats)
    }

    private static func runConvolve(
        _ state: inout ProjectState, _ d: inout Derivation,
        _ s: ConvolveSpec
    ) throws {
        let signal = try numeric(state, table: s.table, column: s.signal, names: d.inputNames)
            .filter { !$0.isNaN }
        let response = try numeric(state, table: s.table, column: s.response, names: d.inputNames)
            .filter { !$0.isNaN }
        let out =
            s.operation == .convolve
            ? Signal.convolveSame(signal, response)
            : Signal.deconvolve(signal, response)
        writeOutputs(
            &state, d.output,
            [.number((0..<out.count).map { Double($0) }), .number(out)])
        d.result = AnalysisResult(
            title: d.name,
            statistics: ["n": Double(out.count), "responseLength": Double(response.count)])
    }

    private static func transpose(_ rows: [[Double]]) -> [[Double]] {
        guard let n = rows.first?.count else { return [] }
        return (0..<n).map { c in rows.map { $0[c] } }
    }
}

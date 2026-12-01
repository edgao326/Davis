import Foundation

public enum DerivationSpec: Codable, Equatable {
    case columnFormula(ColumnFormulaSpec)
    case matrixFormula(MatrixFormulaSpec)
    case fit(FitSpec)
    case statistics(StatisticsSpec)
    case fft(FFTSpec)
    case fftFilter(FFTFilterSpec)
    case smooth(SmoothSpec)
    case interpolate(InterpolateSpec)
    case integrate(IntegrateSpec)
    case differentiate(DifferentiateSpec)
    case correlate(CorrelateSpec)
    case convolve(ConvolveSpec)
    case frequencyCount(FrequencyCountSpec)
    case study(StudySpec)
}

public struct ColumnFormulaSpec: Codable, Equatable {
    public var table: UUID
    public var column: UUID
    public var expression: String

    public init(table: UUID, column: UUID, expression: String) {
        self.table = table
        self.column = column
        self.expression = expression
    }
}

public struct MatrixFormulaSpec: Codable, Equatable {
    public var matrix: UUID
    public var expression: String

    public init(matrix: UUID, expression: String) {
        self.matrix = matrix
        self.expression = expression
    }
}

/// The "Input" block shared by every curve analysis.
public struct DataRange: Codable, Equatable {
    public var table: UUID
    public var x: UUID?
    public var y: UUID
    public var yError: UUID?
    public var rows: Range<Int>?
    public var xMin: Double?
    public var xMax: Double?

    public init(
        table: UUID, x: UUID?, y: UUID, yError: UUID? = nil,
        rows: Range<Int>? = nil, xMin: Double? = nil, xMax: Double? = nil
    ) {
        self.table = table
        self.x = x
        self.y = y
        self.yError = yError
        self.rows = rows
        self.xMin = xMin
        self.xMax = xMax
    }
}

public enum FitModelSpec: Codable, Equatable {
    case linear
    case polynomial(order: Int)
    case expDecay(order: Int)
    case expGrowth
    case boltzmann
    case gauss
    case gaussAmp
    case lorentz
    case multiGauss(peaks: Int)
    case multiLorentz(peaks: Int)
    case custom(expression: String, parameters: [String])

    public var displayName: String {
        switch self {
        case .linear: return "Linear fit"
        case .polynomial(let order): return "Polynomial fit (order \(order))"
        case .expDecay(let order): return "Exponential decay fit (order \(order))"
        case .expGrowth: return "Exponential growth fit"
        case .boltzmann: return "Boltzmann fit"
        case .gauss: return "Gaussian fit"
        case .gaussAmp: return "Gaussian (amplitude) fit"
        case .lorentz: return "Lorentzian fit"
        case .multiGauss(let peaks): return "Multi-peak Gaussian fit (\(peaks) peaks)"
        case .multiLorentz(let peaks): return "Multi-peak Lorentzian fit (\(peaks) peaks)"
        case .custom: return "Custom fit"
        }
    }
}

public enum FitAlgorithm: String, Codable, Equatable {
    case scaledLM, unscaledLM, nelderMead
}

public enum FitErrorScaling: String, Codable, Equatable {
    case automatic, scaled, unscaled
}

public enum FitWeighting: Codable, Hashable {
    case none
    case yError
    case poisson
    case column(UUID)
}

public enum FitCurveOutput: Codable, Equatable {
    case uniform(points: Int)
    case sameX
}

public struct FitSpec: Codable, Equatable {
    public var input: DataRange
    public var weighting: FitWeighting = .none
    public var model: FitModelSpec
    public var initial: [Double]?
    public var centres: [Double]?
    public var fixed: [Bool] = []
    public var algorithm: FitAlgorithm = .scaledLM
    public var tolerance = 1e-4
    public var maxIterations = 1000
    public var errorScaling: FitErrorScaling = .automatic
    public var curve: FitCurveOutput = .sameX
    public var residuals = false

    public var uncertaintyColumn: UUID? {
        switch weighting {
        case .none, .poisson: nil
        case .yError: input.yError
        case .column(let id): id
        }
    }

    public init(
        input: DataRange, model: FitModelSpec, initial: [Double]? = nil,
        centres: [Double]? = nil, fixed: [Bool] = []
    ) {
        self.input = input
        self.model = model
        self.initial = initial
        self.centres = centres
        self.fixed = fixed
    }
}

public enum StatisticsKind: String, Codable, Equatable {
    case columns, rows, quartiles, pearson, spearman
}

public struct StatisticsSpec: Codable, Equatable {
    public var table: UUID
    public var columns: [UUID]
    public var rows: Range<Int>?
    public var kind: StatisticsKind = .columns

    public init(table: UUID, columns: [UUID], rows: Range<Int>? = nil, kind: StatisticsKind = .columns) {
        self.table = table
        self.columns = columns
        self.rows = rows
        self.kind = kind
    }
}

public struct FFTSpec: Codable, Equatable {
    public var table: UUID
    public var real: UUID
    public var imaginary: UUID?
    public var x: UUID?
    public var interval: Double?
    public var inverse = false
    public var normalize = false
    public var shift = false
    public var scope: RowScope?

    public init(
        table: UUID, real: UUID, imaginary: UUID? = nil, x: UUID? = nil,
        interval: Double? = nil, inverse: Bool = false, normalize: Bool = false,
        shift: Bool = false, scope: RowScope? = nil
    ) {
        self.table = table
        self.real = real
        self.imaginary = imaginary
        self.x = x
        self.interval = interval
        self.inverse = inverse
        self.normalize = normalize
        self.shift = shift
        self.scope = scope
    }
}

public enum FFTFilterKind: String, Codable, Equatable {
    case low, high, bandPass, bandBlock
}

public struct FFTFilterSpec: Codable, Equatable {
    public var input: DataRange
    public var kind: FFTFilterKind
    public var f1: Double
    public var f2: Double?
    public var keepDC = true

    public init(
        input: DataRange, kind: FFTFilterKind, f1: Double, f2: Double? = nil,
        keepDC: Bool = true
    ) {
        self.input = input
        self.kind = kind
        self.f1 = f1
        self.f2 = f2
        self.keepDC = keepDC
    }
}

public enum SmoothMethod: Codable, Equatable {
    case savitzkyGolay(left: Int, right: Int, order: Int)
    case movingAverage(points: Int)
    case fft(points: Int)
}

public struct SmoothSpec: Codable, Equatable {
    public var input: DataRange
    public var method: SmoothMethod

    public init(input: DataRange, method: SmoothMethod) {
        self.input = input
        self.method = method
    }
}

public enum InterpolateMethod: String, Codable, Equatable {
    case linear, cubic, akima
}

public struct InterpolateSpec: Codable, Equatable {
    public var input: DataRange
    public var method: InterpolateMethod = .linear
    public var from: Double
    public var to: Double
    public var points: Int

    public init(
        input: DataRange, method: InterpolateMethod = .linear,
        from: Double, to: Double, points: Int
    ) {
        self.input = input
        self.method = method
        self.from = from
        self.to = to
        self.points = points
    }
}

public struct IntegrateSpec: Codable, Equatable {
    public var input: DataRange
    public var method: InterpolateMethod = .linear
    public var from: Double?
    public var to: Double?

    public init(
        input: DataRange, method: InterpolateMethod = .linear,
        from: Double? = nil, to: Double? = nil
    ) {
        self.input = input
        self.method = method
        self.from = from
        self.to = to
    }
}

public struct DifferentiateSpec: Codable, Equatable {
    public var input: DataRange

    public init(input: DataRange) {
        self.input = input
    }
}

public struct CorrelateSpec: Codable, Equatable {
    public var table: UUID
    public var x: UUID
    public var y: UUID?

    public init(table: UUID, x: UUID, y: UUID? = nil) {
        self.table = table
        self.x = x
        self.y = y
    }
}

public enum ConvolveOperation: String, Codable, Equatable {
    case convolve, deconvolve
}

public struct ConvolveSpec: Codable, Equatable {
    public var table: UUID
    public var signal: UUID
    public var response: UUID
    public var operation: ConvolveOperation = .convolve

    public init(
        table: UUID, signal: UUID, response: UUID,
        operation: ConvolveOperation = .convolve
    ) {
        self.table = table
        self.signal = signal
        self.response = response
        self.operation = operation
    }
}

/// SciDAVis "Frequency Count": bins one column and lists, per bin, its start,
/// the count, the running total and the running percentage. All three bin
/// fields `nil` means automatic bins (`Statistics.automaticBins`).
public struct FrequencyCountSpec: Codable, Equatable {
    public var table: UUID
    public var column: UUID
    public var begin: Double?
    public var end: Double?
    public var binSize: Double?

    public init(
        table: UUID, column: UUID, begin: Double? = nil, end: Double? = nil,
        binSize: Double? = nil
    ) {
        self.table = table
        self.column = column
        self.begin = begin
        self.end = end
        self.binSize = binSize
    }

    public var isAutomatic: Bool { begin == nil && end == nil && binSize == nil }
}

import Foundation

public struct Derivation: Codable, Equatable {
    public var id: UUID
    public var name: String
    public var spec: DerivationSpec
    public var live = true
    public var status: DerivationStatus = .ok
    public var output: OutputTarget
    public var result: AnalysisResult?
    public var inputRevisions: [UUID: UInt64] = [:]
    public init(id: UUID, name: String, spec: DerivationSpec, output: OutputTarget) {
        self.id = id; self.name = name; self.spec = spec; self.output = output
    }
}

public enum DerivationStatus: Codable, Equatable { case ok, failed(String) }
public struct OutputTarget: Codable, Equatable { public var table: UUID; public var columns: [UUID] }

public enum DerivationSpec: Codable, Equatable {
    case columnFormula(ColumnFormulaSpec), matrixFormula(MatrixFormulaSpec)
    case fit(FitSpec), statistics(StatisticsSpec), fft(FFTSpec), fftFilter(FFTFilterSpec)
    case smooth(SmoothSpec), interpolate(InterpolateSpec), integrate(IntegrateSpec)
    case differentiate(DifferentiateSpec), correlate(CorrelateSpec), convolve(ConvolveSpec)
}

public struct ColumnFormulaSpec: Codable, Equatable { public var table: UUID; public var column: UUID; public var expression: String }
public struct MatrixFormulaSpec: Codable, Equatable { public var matrix: UUID; public var expression: String }
public struct DataRange: Codable, Equatable {
    public var table: UUID; public var x: UUID?; public var y: UUID; public var yError: UUID?
    public var rows: Range<Int>?; public var xMin: Double?; public var xMax: Double?
    public init(table: UUID, x: UUID?, y: UUID, yError: UUID? = nil, rows: Range<Int>? = nil, xMin: Double? = nil, xMax: Double? = nil) {
        self.table = table; self.x = x; self.y = y; self.yError = yError; self.rows = rows; self.xMin = xMin; self.xMax = xMax
    }
}
public enum FitWeighting: Codable, Equatable { case none, yError, poisson, column(UUID) }
public enum FitModelDefinition: Codable, Equatable { case builtin(name: String, order: Int = 2, count: Int = 2), expression(String, parameters: [String]) }
public enum FitCurveOutput: Codable, Equatable { case uniform(points: Int), sameX }
public struct FitSpec: Codable, Equatable {
    public var input: DataRange; public var weighting: FitWeighting = .none; public var model: FitModelDefinition
    public var initial: [Double]; public var fixed: [Bool]; public var scaledLM = true; public var tolerance = 1e-4
    public var maxIterations = 1000; public var scaleErrors = true; public var curve: FitCurveOutput? = .sameX; public var residuals = true
    public init(input: DataRange, model: FitModelDefinition, initial: [Double], fixed: [Bool]) {
        self.input = input; self.model = model; self.initial = initial; self.fixed = fixed
    }
}
public enum StatisticsKind: Codable, Equatable { case columns, rows }
public struct StatisticsSpec: Codable, Equatable { public var table: UUID; public var columns: [UUID]; public var rows: Range<Int>?; public var kind: StatisticsKind }
public struct FFTSpec: Codable, Equatable { public var table: UUID; public var real: UUID; public var imaginary: UUID?; public var x: UUID?; public var interval: Double?; public var inverse = false; public var normalizeAmplitude = false; public var shift = false }
public enum FFTFilterKindSpec: String, Codable, Equatable { case low, high, bandPass, bandBlock }
public struct FFTFilterSpec: Codable, Equatable { public var input: DataRange; public var kind: FFTFilterKindSpec; public var f1: Double; public var f2: Double?; public var keepDC = true }
public enum SmoothMethodSpec: Codable, Equatable { case savitzkyGolay(left: Int, right: Int, order: Int), movingAverage(points: Int), fft(points: Int) }
public struct SmoothSpec: Codable, Equatable { public var input: DataRange; public var method: SmoothMethodSpec }
public enum InterpolationMethodSpec: String, Codable, Equatable { case linear, cubic, akima }
public struct InterpolateSpec: Codable, Equatable { public var input: DataRange; public var method: InterpolationMethodSpec; public var from: Double; public var to: Double; public var points: Int }
public struct IntegrateSpec: Codable, Equatable { public var input: DataRange; public var from: Double?; public var to: Double? }
public struct DifferentiateSpec: Codable, Equatable { public var input: DataRange }
public struct CorrelateSpec: Codable, Equatable { public var table: UUID; public var x: UUID; public var y: UUID? }
public enum ConvolveOperation: String, Codable, Equatable { case convolve, deconvolve }
public struct ConvolveSpec: Codable, Equatable { public var table: UUID; public var signal: UUID; public var response: UUID; public var operation: ConvolveOperation }

import Foundation
import DavisNumerics

public enum FunctionCategory: String, CaseIterable {
    case basic = "Basic"
    case trigonometric = "Trigonometric"
    case exponential = "Exponential"
    case rounding = "Rounding"
    case statistics = "Statistics"
    case special = "Special"
    case table = "Table"
}

public enum FunctionArity: Equatable {
    case fixed(Int)
    case variadic(minimum: Int)
    case range(minimum: Int, maximum: Int)

    func accepts(_ count: Int) -> Bool {
        switch self {
        case .fixed(let expected): return count == expected
        case .variadic(let minimum): return count >= minimum
        case .range(let minimum, let maximum): return count >= minimum && count <= maximum
        }
    }
}

public struct FunctionEntry {
    public var name: String
    public var arity: FunctionArity
    public var category: FunctionCategory
    public var signature: String
    public var summary: String
    public var example: String
    public var implementation: ([Double], EvaluationContext) -> Double

    public init(name: String, arity: FunctionArity, category: FunctionCategory, signature: String,
                summary: String, example: String,
                implementation: @escaping ([Double], EvaluationContext) -> Double) {
        self.name = name
        self.arity = arity
        self.category = category
        self.signature = signature
        self.summary = summary
        self.example = example
        self.implementation = implementation
    }
}

public enum FunctionLibrary {
    private static func unary(_ name: String, _ category: FunctionCategory, _ signature: String,
                              _ summary: String, _ example: String,
                              _ body: @escaping (Double) -> Double) -> FunctionEntry {
        FunctionEntry(name: name, arity: .fixed(1), category: category, signature: signature,
                      summary: summary, example: example) { args, _ in body(args[0]) }
    }

    private static func binary(_ name: String, _ category: FunctionCategory, _ signature: String,
                               _ summary: String, _ example: String,
                               _ body: @escaping (Double, Double) -> Double) -> FunctionEntry {
        FunctionEntry(name: name, arity: .fixed(2), category: category, signature: signature,
                      summary: summary, example: example) { args, _ in body(args[0], args[1]) }
    }

    private static func variadic(_ name: String, _ signature: String, _ summary: String, _ example: String,
                                 _ body: @escaping ([Double]) -> Double) -> FunctionEntry {
        FunctionEntry(name: name, arity: .variadic(minimum: 1), category: .statistics,
                      signature: signature, summary: summary, example: example) { args, _ in body(args) }
    }

    public static let all: [FunctionEntry] = [
        unary("abs", .basic, "abs(x)", "Returns the magnitude of x.", "abs(-3.5)", abs),
        unary("acos", .trigonometric, "acos(x)", "Returns the inverse cosine of x in radians.", "acos(1)", acos),
        unary("acosh", .trigonometric, "acosh(x)", "Returns the inverse hyperbolic cosine of x.", "acosh(1)", acosh),
        unary("asin", .trigonometric, "asin(x)", "Returns the inverse sine of x in radians.", "asin(1)", asin),
        unary("asinh", .trigonometric, "asinh(x)", "Returns the inverse hyperbolic sine of x.", "asinh(0)", asinh),
        unary("atan", .trigonometric, "atan(x)", "Returns the inverse tangent of x in radians.", "atan(1)", atan),
        unary("atanh", .trigonometric, "atanh(x)", "Returns the inverse hyperbolic tangent of x.", "atanh(0)", atanh),
        variadic("avg", "avg(x,y,...)", "Returns the mean of its arguments.", "avg(1,2,3)", { $0.reduce(0, +) / Double($0.count) }),
        unary("bessel_j0", .special, "bessel_j0(x)", "Evaluates the Bessel function J0.", "bessel_j0(1)", j0),
        unary("bessel_j1", .special, "bessel_j1(x)", "Evaluates the Bessel function J1.", "bessel_j1(1)", j1),
        binary("bessel_jn", .special, "bessel_jn(x,n)", "Evaluates the integer-order Bessel function Jn at x.", "bessel_jn(3,2)", { x, n in
            guard let order = integer(n) else { return .nan }
            return SpecialFunctions.besselJ(order, x)
        }),
        binary("bessel_jn_zero", .special, "bessel_jn_zero(n,s)", "Returns the s-th positive zero of Jn.", "bessel_jn_zero(0,1)", { n, s in
            guard let order = integer(n), let zero = integer(s) else { return .nan }
            return SpecialFunctions.besselJnZero(order, zero)
        }),
        unary("bessel_y0", .special, "bessel_y0(x)", "Evaluates the Bessel function Y0.", "bessel_y0(1)", y0),
        unary("bessel_y1", .special, "bessel_y1(x)", "Evaluates the Bessel function Y1.", "bessel_y1(1)", y1),
        binary("bessel_yn", .special, "bessel_yn(x,n)", "Evaluates the integer-order Bessel function Yn at x.", "bessel_yn(3,2)", { x, n in
            guard let order = integer(n) else { return .nan }
            return SpecialFunctions.besselY(order, x)
        }),
        binary("beta", .special, "beta(a,b)", "Evaluates the beta function.", "beta(2.5,1.5)", SpecialFunctions.beta),
        unary("ceil", .rounding, "ceil(x)", "Rounds x upward to an integer.", "ceil(-1.5)", ceil),
        unary("cos", .trigonometric, "cos(x)", "Returns the cosine of x radians.", "cos(0)", cos),
        unary("cosh", .trigonometric, "cosh(x)", "Returns the hyperbolic cosine of x.", "cosh(0)", cosh),
        unary("erf", .special, "erf(x)", "Evaluates the error function.", "erf(0.5)", erf),
        unary("erfc", .special, "erfc(x)", "Evaluates the complementary error function.", "erfc(0.5)", erfc),
        unary("erfz", .special, "erfz(x)", "Evaluates the standard normal density.", "erfz(1)", SpecialFunctions.erfz),
        unary("erfq", .special, "erfq(x)", "Evaluates the standard normal upper-tail probability.", "erfq(1)", SpecialFunctions.erfq),
        unary("exp", .exponential, "exp(x)", "Raises e to the power x.", "exp(1)", exp),
        unary("floor", .rounding, "floor(x)", "Rounds x downward to an integer.", "floor(-1.5)", floor),
        unary("gamma", .special, "gamma(x)", "Evaluates the gamma function.", "gamma(5)", tgamma),
        unary("gammaln", .special, "gammaln(x)", "Returns the logarithm of the absolute gamma function.", "gammaln(10.3)", SpecialFunctions.gammaln),
        unary("hazard", .special, "hazard(x)", "Evaluates the standard normal hazard function.", "hazard(1)", SpecialFunctions.hazard),
        unary("ln", .exponential, "ln(x)", "Returns the natural logarithm of x.", "ln(e)", log),
        unary("log", .exponential, "log(x)", "Returns the base-10 logarithm of x.", "log(1000)", Darwin.log10),
        unary("log10", .exponential, "log10(x)", "Returns the base-10 logarithm of x.", "log10(1000)", Darwin.log10),
        unary("log2", .exponential, "log2(x)", "Returns the base-2 logarithm of x.", "log2(8)", Darwin.log2),
        variadic("min", "min(x,y,...)", "Returns the smallest argument.", "min(3,1,2)", { $0.min() ?? .nan }),
        variadic("max", "max(x,y,...)", "Returns the largest argument.", "max(3,1,2)", { $0.max() ?? .nan }),
        binary("mod", .basic, "mod(x,y)", "Returns the remainder of x divided by y with truncation toward zero.", "mod(7,3)", { $0.truncatingRemainder(dividingBy: $1) }),
        binary("pow", .basic, "pow(x,y)", "Raises x to the power y.", "pow(2,10)", pow),
        unary("rint", .rounding, "rint(x)", "Rounds x to the nearest integer, halves to even.", "rint(2.5)", rint),
        unary("sign", .basic, "sign(x)", "Returns -1, 0, or 1 according to the sign of x.", "sign(-2)", { $0 == 0 ? 0 : ($0 > 0 ? 1 : -1) }),
        unary("sin", .trigonometric, "sin(x)", "Returns the sine of x radians.", "sin(pi/2)", sin),
        unary("sinh", .trigonometric, "sinh(x)", "Returns the hyperbolic sine of x.", "sinh(0)", sinh),
        unary("sqrt", .basic, "sqrt(x)", "Returns the square root of x.", "sqrt(16)", sqrt),
        variadic("sum", "sum(x,y,...)", "Returns the sum of its arguments.", "sum(1,2,3,4)", { $0.reduce(0, +) }),
        unary("tan", .trigonometric, "tan(x)", "Returns the tangent of x radians.", "tan(pi/4)", tan),
        unary("tanh", .trigonometric, "tanh(x)", "Returns the hyperbolic tangent of x.", "tanh(0)", tanh),
        unary("w0", .special, "w0(x)", "Evaluates the principal branch of Lambert W.", "w0(1)", SpecialFunctions.w0),
        unary("wm1", .special, "wm1(x)", "Evaluates the negative-one branch of Lambert W.", "wm1(-0.2)", SpecialFunctions.wm1),
        FunctionEntry(name: "col", arity: .range(minimum: 1, maximum: 2), category: .table,
                      signature: "col(name[, row])", summary: "Reads a column value in the current table.",
                      example: "col(\"y\", i+1)") { _, _ in .nan },
        FunctionEntry(name: "tablecol", arity: .range(minimum: 2, maximum: 3), category: .table,
                      signature: "tablecol(table, column[, row])", summary: "Reads a column value in another table.",
                      example: "tablecol(\"T\", \"z\")") { _, _ in .nan },
        FunctionEntry(name: "cell", arity: .fixed(2), category: .table,
                      signature: "cell(i,j)", summary: "Reads a matrix cell.",
                      example: "cell(i,j)") { args, context in
                          guard let i = integer(args[0]), let j = integer(args[1]) else { return .nan }
                          return context.cell(i: i, j: j)
                      },
    ]

    public static let byName: [String: FunctionEntry] = Dictionary(uniqueKeysWithValues: all.map { ($0.name, $0) })

    private static func integer(_ value: Double) -> Int? {
        Int(exactly: value.rounded(.towardZero))
    }
}

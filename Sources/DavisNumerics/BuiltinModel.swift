import Foundation

public enum BuiltinModel: CaseIterable {
    case linear
    case polynomial(order: Int)
    case expGrowth
    case expDecay1
    case expDecay2
    case expDecay3
    case boltzmann
    case gauss
    case gaussAmp
    case lorentz
    case multiGauss(count: Int)
    case multiLorentz(count: Int)

    public static var allCases: [BuiltinModel] {
        [.linear, .polynomial(order: 2), .expGrowth, .expDecay1, .expDecay2, .expDecay3,
         .boltzmann, .gauss, .gaussAmp, .lorentz, .multiGauss(count: 2), .multiLorentz(count: 2)]
    }

    public var formula: String {
        switch self {
        case .linear: return "A*x+B"
        case .polynomial(let order):
                if order == 0 { return "a0" }
                return (0...order).map { index in
                    index == 0 ? "a0" : (index == 1 ? "a1*x" : "a\(index)*x^\(index)")
                }.joined(separator: "+")
        case .expGrowth: return "y0+A*exp(x/t)"
        case .expDecay1: return "y0+A*exp(-x/t)"
        case .expDecay2: return "y0+A1*exp(-x/t1)+A2*exp(-x/t2)"
        case .expDecay3: return "y0+A1*exp(-x/t1)+A2*exp(-x/t2)+A3*exp(-x/t3)"
        case .boltzmann: return "(A1-A2)/(1+exp((x-x0)/dx))+A2"
        case .gauss: return "y0+A*sqrt(2/PI)/w*exp(-2*((x-xc)/w)^2)"
        case .gaussAmp: return "y0+A*exp(-(x-xc)^2/(2*w^2))"
        case .lorentz: return "y0+2*A/PI*w/(4*(x-xc)^2+w^2)"
        case .multiGauss(let count): return "y0+" + (1...count).map { "A\($0)*sqrt(2/PI)/w\($0)*exp(-2*((x-xc\($0))/w\($0))^2)" }.joined(separator: "+")
        case .multiLorentz(let count): return "y0+" + (1...count).map { "2*A\($0)/PI*w\($0)/(4*(x-xc\($0))^2+w\($0)^2)" }.joined(separator: "+")
        }
    }

    public var parameterNames: [String] {
        switch self {
        case .linear: return ["A", "B"]
        case .polynomial(let order): return (0...order).map { "a\($0)" }
        case .expGrowth, .expDecay1: return ["y0", "A", "t"]
        case .expDecay2: return ["y0", "A1", "t1", "A2", "t2"]
        case .expDecay3: return ["y0", "A1", "t1", "A2", "t2", "A3", "t3"]
        case .boltzmann: return ["A1", "A2", "x0", "dx"]
        case .gauss, .gaussAmp, .lorentz: return ["y0", "A", "xc", "w"]
        case .multiGauss(let count), .multiLorentz(let count):
            var names = ["y0"]
            for index in 1...count { names += ["A\(index)", "xc\(index)", "w\(index)"] }
            return names
        }
    }

    public var parameterMeaning: [String] {
        switch self {
        case .linear: return ["slope", "y-intercept"]
        case .polynomial(let order): return (0...order).map { "coefficient a\($0)" }
        case .expGrowth, .expDecay1: return ["offset", "amplitude", "lifetime"]
        case .expDecay2, .expDecay3:
            return parameterNames.map { name in
                if name == "y0" { return "offset" }
                if name.hasPrefix("A") { return "amplitude \(name)" }
                return "lifetime \(name)"
            }
        case .boltzmann: return ["initial value", "final value", "centre", "time constant"]
        case .gauss, .lorentz: return ["offset", "area", "centre", "width"]
        case .gaussAmp: return ["offset", "height", "centre", "width"]
        case .multiGauss, .multiLorentz:
            return parameterNames.map { name in
                if name == "y0" { return "offset" }
                if name.hasPrefix("A") { return "area \(name)" }
                if name.hasPrefix("xc") { return "centre \(name)" }
                return "width \(name)"
            }
        }
    }

    public func model() -> FitModel {
        let gradient: ((Double, [Double]) -> [Double])?
        if case .linear = self { gradient = { x, _ in [x, 1] } } else { gradient = nil }
        return FitModel(parameterNames: parameterNames, gradient: gradient) { x, p in
            switch self {
            case .linear:
                return p[0] * x + p[1]
            case .polynomial:
                var value = 0.0
                var power = 1.0
                for coefficient in p {
                    value += coefficient * power
                    power *= x
                }
                return value
            case .expGrowth:
                return p[0] + p[1] * exp(x / p[2])
            case .expDecay1:
                return p[0] + p[1] * exp(-x / p[2])
            case .expDecay2:
                return p[0] + p[1] * exp(-x / p[2]) + p[3] * exp(-x / p[4])
            case .expDecay3:
                return p[0] + p[1] * exp(-x / p[2]) + p[3] * exp(-x / p[4]) + p[5] * exp(-x / p[6])
            case .boltzmann:
                return (p[0] - p[1]) / (1 + exp((x - p[2]) / p[3])) + p[1]
            case .gauss:
                return ReferenceData.gauss(x, y0: p[0], area: p[1], center: p[2], width: p[3])
            case .gaussAmp:
                return p[0] + p[1] * exp(-pow(x - p[2], 2) / (2 * p[3] * p[3]))
            case .lorentz:
                return ReferenceData.lorentz(x, y0: p[0], area: p[1], center: p[2], width: p[3])
            case .multiGauss(let count):
                var value = p[0]
                for index in 0..<count {
                    let base = 1 + 3 * index
                    value += ReferenceData.gauss(x, y0: 0, area: p[base], center: p[base + 1], width: p[base + 2])
                }
                return value
            case .multiLorentz(let count):
                var value = p[0]
                for index in 0..<count {
                    let base = 1 + 3 * index
                    value += ReferenceData.lorentz(x, y0: 0, area: p[base], center: p[base + 1], width: p[base + 2])
                }
                return value
            }
        }
    }

    public func initialGuess(x: [Double], y: [Double]) -> [Double] {
        initialGuess(x: x, y: y, centres: nil)
    }

    public func initialGuess(x: [Double], y: [Double], centres: [Double]?) -> [Double] {
        InitialGuess.guess(for: self, x: x, y: y, centres: centres)
    }
}

import Foundation

public struct ReferenceXY: Equatable {
    public var x: [Double]
    public var y: [Double]
    public var xError: [Double]?
    public var yError: [Double]?

    public init(x: [Double], y: [Double], xError: [Double]? = nil, yError: [Double]? = nil) {
        self.x = x
        self.y = y
        self.xError = xError
        self.yError = yError
    }
}

public enum ReferenceData {
    public static func S01() -> ReferenceXY {
        ReferenceXY(
            x: [1, 2.2, 3, 4.5, 5.2, 7.1, 8.2],
            y: [4.2, 3.1, 1.7, -2.1, -3.2, -1.2, 0.5]
        )
    }

    public static func S03() -> ReferenceXY {
        ReferenceXY(
            x: [1, 2.2, 3, 4, 5.5, 7, 9.2, 10, 11.0],
            y: [2, 3, 5.2, 6.1, 7.2, 8.3, 6.2, 5.5, 3.2],
            xError: [0.1, 0.15, 0.26, 0.305, 0.36, 0.415, 0.31, 0.275, 0.16],
            yError: [0.2, 0.1, 0.52, 0.61, 0.72, 0.83, 0.62, 0.55, 0.32]
        )
    }

    public static func S02() -> (x1: [Double], y1: [Double], x2: [Double], y2: [Double]) {
        (
            x1: [1, 2, 4, 6, 7, 8, 10],
            y1: [2, 3, 5, 4, 8, 6, 2],
            x2: [2, 3, 4, 6, 7, 8],
            y2: [3, 5, 6, 5, 8, 9]
        )
    }

    public static func D_exp() -> ReferenceXY {
        generated(count: 81, seed: 42, firstX: 0, step: 0.25, sigma: 0.2) { x in
            2 + 10 * exp(-x / 3.5)
        }
    }

    public static func D_gauss() -> ReferenceXY {
        generated(count: 101, seed: 7, firstX: -5, step: 0.1, sigma: 0.05) { x in
            gauss(x, y0: 1, area: 10, center: 0.5, width: 1.5)
        }
    }

    public static func D_lorentz() -> ReferenceXY {
        generated(count: 101, seed: 11, firstX: -5, step: 0.1, sigma: 0.03) { x in
            lorentz(x, y0: 0.5, area: 8, center: -1, width: 1.2)
        }
    }

    public static func D_boltz() -> ReferenceXY {
        generated(count: 51, seed: 13, firstX: 0, step: 0.2, sigma: 0.1) { x in
            (1 - 9) / (1 + exp((x - 5) / 0.8)) + 9
        }
    }

    public static func D_2peak() -> ReferenceXY {
        generated(count: 201, seed: 17, firstX: 0, step: 0.05, sigma: 0.03) { x in
            gauss(x, y0: 0.2, area: 5, center: 3, width: 0.8)
                + gauss(x, y0: 0, area: 8, center: 6.5, width: 1.2)
        }
    }

    public static func D_signal() -> ReferenceXY {
        generated(count: 256, seed: 23, firstX: 0, step: 0.004, sigma: 0.1) { t in
            sin(2 * Double.pi * 5 * t) + 0.5 * sin(2 * Double.pi * 40 * t)
        }
    }

    public static func gauss(_ x: Double, y0: Double, area: Double, center: Double, width: Double) -> Double {
        y0 + area * sqrt(2 / Double.pi) / width * exp(-2 * pow((x - center) / width, 2))
    }

    public static func lorentz(_ x: Double, y0: Double, area: Double, center: Double, width: Double) -> Double {
        y0 + 2 * area / Double.pi * width / (4 * pow(x - center, 2) + width * width)
    }

    private static func generated(count: Int, seed: UInt64, firstX: Double, step: Double,
                                  sigma: Double, model: (Double) -> Double) -> ReferenceXY {
        var rng = SplitMix64(seed: seed)
        var x: [Double] = []
        var y: [Double] = []
        x.reserveCapacity(count)
        y.reserveCapacity(count)
        for index in 0..<count {
            let xv = firstX + step * Double(index)
            x.append(xv)
            y.append(model(xv) + sigma * rng.normal())
        }
        return ReferenceXY(x: x, y: y)
    }
}

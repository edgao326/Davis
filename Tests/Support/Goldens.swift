import Foundation
#if canImport(Testing)
import Testing
#endif

public enum Goldens {
    private static let root: [String: Any] = {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("numeric-goldens.json")
        guard let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data),
              let dictionary = object as? [String: Any] else {
            preconditionFailure("numeric-goldens.json missing or invalid at \(url.path)")
        }
        return dictionary
    }()

    private static func node(_ path: String) -> Any {
        var current: Any = root
        let components = path.split(separator: ".").map(String.init)
        var index = 0
        while index < components.count {
            guard let dictionary = current as? [String: Any] else {
                preconditionFailure("missing golden path \(path)")
            }
            var matched = false
            for length in stride(from: components.count - index, through: 1, by: -1) {
                let key = components[index..<(index + length)].joined(separator: ".")
                if let next = dictionary[key] {
                    current = next
                    index += length
                    matched = true
                    break
                }
            }
            if !matched {
                preconditionFailure("missing golden path \(path)")
            }
        }
        return current
    }

    public static func value(_ path: String) -> Double {
        number(node(path))
    }

    public static func doubles(_ path: String) -> [Double] {
        doubleArray(node(path))
    }

    public static func ints(_ path: String) -> [Int] {
        intArray(node(path))
    }

    public static func strings(_ path: String) -> [String] {
        guard let array = node(path) as? [Any] else {
            preconditionFailure("golden path \(path) is not an array")
        }
        return array.map { element in
            guard let string = element as? String else {
                preconditionFailure("golden path \(path) contains a non-string")
            }
            return string
        }
    }

    public static func matrix(_ path: String) -> [[Double]] {
        matrixArray(node(path))
    }

    public static func object(_ path: String) -> [String: Any] {
        objectAny(node(path))
    }

    public static func array(_ path: String) -> [Any] {
        guard let array = node(path) as? [Any] else {
            preconditionFailure("golden path \(path) is not an array")
        }
        return array
    }

    public static func objectAny(_ object: Any?) -> [String: Any] {
        guard let dictionary = object as? [String: Any] else {
            preconditionFailure("golden value is not an object")
        }
        return dictionary
    }


    public static func arrayAny(_ object: Any?) -> [Any] {
        guard let array = object as? [Any] else {
            preconditionFailure("golden value is not an array")
        }
        return array
    }

    public static func number(_ object: Any?) -> Double {
        guard let number = object as? NSNumber else {
            preconditionFailure("golden value is not a number")
        }
        return number.doubleValue
    }

    public static func doubleArray(_ object: Any?) -> [Double] {
        guard let array = object as? [Any] else {
            preconditionFailure("golden value is not an array")
        }
        return array.map { number($0) }
    }

    public static func intArray(_ object: Any?) -> [Int] {
        guard let array = object as? [Any] else {
            preconditionFailure("golden value is not an array")
        }
        return array.map { element in
            guard let number = element as? NSNumber else {
                preconditionFailure("golden value is not a number")
            }
            return number.intValue
        }
    }

    public static func matrixArray(_ object: Any?) -> [[Double]] {
        guard let array = object as? [Any] else {
            preconditionFailure("golden value is not a matrix")
        }
        return array.map { doubleArray($0) }
    }

#if canImport(Testing)
    public static func expectClose(_ a: Double, _ b: Double, rel: Double = 0, abs absTol: Double = 0,
                                   sourceLocation: SourceLocation = #_sourceLocation) {
        let tolerance = max(absTol, rel * max(Swift.abs(a), Swift.abs(b)))
        #expect(Swift.abs(a - b) <= tolerance, "\(a) is not close to \(b) (tolerance \(tolerance))", sourceLocation: sourceLocation)
    }

    public static func expectClose(_ a: [Double], _ b: [Double], rel: Double = 0, abs absTol: Double = 0,
                                   sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(a.count == b.count, "array counts differ: \(a.count) vs \(b.count)", sourceLocation: sourceLocation)
        for (left, right) in zip(a, b) {
            expectClose(left, right, rel: rel, abs: absTol, sourceLocation: sourceLocation)
        }
    }
#endif
}

public extension Goldens {
    /// Top-level reference groups in numeric-goldens.json (e.g. "fft", "fit_gauss").
    static var topLevelGroups: [String] {
        root.keys.sorted()
    }
}

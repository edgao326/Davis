import Foundation

public enum Contours {
    public static func lines(values: [Double], rows: Int, columns: Int, level: Double) -> [[(x: Double, y: Double)]] {
        guard rows > 1, columns > 1, values.count / columns == rows,
            values.count % columns == 0
        else { return [] }
        typealias Point = (x: Double, y: Double)
        typealias Segment = (a: Point, b: Point)
        var segments: [Segment] = []

        func value(_ row: Int, _ column: Int) -> Double { values[row * columns + column] }
        func interpolate(_ firstValue: Double, _ secondValue: Double) -> Double {
            (level - firstValue) / (secondValue - firstValue)
        }

        for row in 0..<(rows - 1) {
            for column in 0..<(columns - 1) {
                let v0 = value(row, column)
                let v1 = value(row, column + 1)
                let v2 = value(row + 1, column + 1)
                let v3 = value(row + 1, column)
                var mask = 0
                if v0 >= level { mask |= 1 }
                if v1 >= level { mask |= 2 }
                if v2 >= level { mask |= 4 }
                if v3 >= level { mask |= 8 }
                if mask == 0 || mask == 15 { continue }

                var points: [Int: Point] = [:]
                if v0 != v1 && (v0 - level) * (v1 - level) <= 0 {
                    points[0] = (Double(column) + interpolate(v0, v1), Double(row))
                }
                if v1 != v2 && (v1 - level) * (v2 - level) <= 0 {
                    points[1] = (Double(column + 1), Double(row) + interpolate(v1, v2))
                }
                if v3 != v2 && (v3 - level) * (v2 - level) <= 0 {
                    points[2] = (Double(column) + interpolate(v3, v2), Double(row + 1))
                }
                if v0 != v3 && (v0 - level) * (v3 - level) <= 0 {
                    points[3] = (Double(column), Double(row) + interpolate(v0, v3))
                }

                func add(_ first: Int, _ second: Int) {
                    if let a = points[first], let b = points[second],
                       abs(a.x - b.x) > 1e-14 || abs(a.y - b.y) > 1e-14 {
                        segments.append((a, b))
                    }
                }
                switch mask {
                case 1, 14: add(0, 3)
                case 2, 13: add(0, 1)
                case 4, 11: add(1, 2)
                case 8, 7: add(2, 3)
                case 3, 12: add(1, 3)
                case 6, 9: add(0, 2)
                case 5, 10:
                    let centre = (v0 + v1 + v2 + v3) / 4
                    let highCentre = centre >= level
                    if (mask == 5 && highCentre) || (mask == 10 && !highCentre) {
                        add(0, 1)
                        add(2, 3)
                    } else {
                        add(0, 3)
                        add(1, 2)
                    }
                default: break
                }
            }
        }
        return joinSegments(segments)
    }

    private static func joinSegments(_ input: [(a: (x: Double, y: Double), b: (x: Double, y: Double))])
        -> [[(x: Double, y: Double)]] {
        typealias Point = (x: Double, y: Double)
        var segments = input
        var lines: [[Point]] = []
        let tolerance = 1e-10
        func close(_ a: Point, _ b: Point) -> Bool {
            abs(a.x - b.x) <= tolerance && abs(a.y - b.y) <= tolerance
        }
        while !segments.isEmpty {
            let first = segments.removeLast()
            var line: [Point] = [first.a, first.b]
            var changed = true
            while changed {
                changed = false
                for index in segments.indices {
                    let segment = segments[index]
                    if close(line[line.count - 1], segment.a) {
                        line.append(segment.b)
                    } else if close(line[line.count - 1], segment.b) {
                        line.append(segment.a)
                    } else if close(line[0], segment.b) {
                        line.insert(segment.a, at: 0)
                    } else if close(line[0], segment.a) {
                        line.insert(segment.b, at: 0)
                    } else {
                        continue
                    }
                    segments.remove(at: index)
                    changed = true
                    break
                }
            }
            lines.append(line)
        }
        return lines
    }
}

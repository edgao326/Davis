import Foundation
import Testing
@testable import DavisNumerics

@Test func circularContourIsOneClosedPolyline() {
    let rows = 21
    let columns = 21
    var values: [Double] = []
    for row in 0..<rows {
        for column in 0..<columns {
            let x = Double(column - 10)
            let y = Double(row - 10)
            values.append(x * x + y * y)
        }
    }
    let level = 0.25 * (values.max() ?? 0)
    let lines = Contours.lines(values: values, rows: rows, columns: columns, level: level)
    #expect(lines.count == 1)
    guard let line = lines.first else { return }
    #expect(line.count > 8)
    #expect(abs(line[0].x - line[line.count - 1].x) < 1e-10)
    #expect(abs(line[0].y - line[line.count - 1].y) < 1e-10)
    for point in line {
        let radius = hypot(point.x - 10, point.y - 10)
        #expect(abs(radius - sqrt(level)) < 1.5)
    }
}

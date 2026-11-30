import DavisCore
import DavisFormula
import Foundation

struct PlotPoint3D: Equatable {
    var x: Double
    var y: Double
    var z: Double

    init(_ x: Double, _ y: Double, _ z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    subscript(axis: Int) -> Double {
        get { axis == 0 ? x : axis == 1 ? y : z }
        set {
            switch axis {
            case 0: x = newValue
            case 1: y = newValue
            default: z = newValue
            }
        }
    }
}

struct Plot3DData {
    var points: [PlotPoint3D?] = []
    var columns: Int?
    var style: XYZPlotStyle?
    var titles = ["X", "Y", "Z"]

    static func resolve(_ source: Plot3DSource, data: DataProvider) -> Self {
        switch source {
        case .matrix(let id):
            guard let matrix = data.matrix(id) else { return Self() }
            return grid(
                columns: matrix.columns, rows: matrix.rows,
                xFrom: matrix.xFrom, xTo: matrix.xTo, yFrom: matrix.yFrom, yTo: matrix.yTo
            ) { col, row, _, _ in
                matrix.value(row: row, column: col) ?? .nan
            }
        case .function(let spec):
            guard let formula = try? Formula(spec.expression) else { return Self() }
            return grid(
                columns: min(101, max(2, spec.columns)), rows: min(101, max(2, spec.rows)),
                xFrom: spec.xFrom, xTo: spec.xTo, yFrom: spec.yFrom, yTo: spec.yTo
            ) { _, _, x, y in
                formula.evaluate(SurfaceContext(x: x, y: y))
            }
        case .columns(let id, let x, let y, let z, let style):
            guard let table = data.table(id) else { return Self() }
            let columns = [x, y, z].compactMap { id in table.columns.first { $0.id == id } }
            guard columns.count == 3 else { return Self() }
            let points: [PlotPoint3D?] = (0..<table.rowCount).map { row in
                guard columns.allSatisfy({ !$0.masked.contains(row) }),
                    let x = SeriesGeometry.numericValue(columns[0], row: row), x.isFinite,
                    let y = SeriesGeometry.numericValue(columns[1], row: row), y.isFinite,
                    let z = SeriesGeometry.numericValue(columns[2], row: row), z.isFinite
                else { return nil }
                return PlotPoint3D(x, y, z)
            }
            return Self(points: points, style: style, titles: columns.map(\.name))
        }
    }

    private static func grid(
        columns: Int, rows: Int, xFrom: Double, xTo: Double, yFrom: Double, yTo: Double,
        sample: (Int, Int, Double, Double) -> Double
    ) -> Self {
        guard columns > 0, rows > 0,
            [xFrom, xTo, yFrom, yTo].allSatisfy(\.isFinite)
        else { return Self() }
        let nx = min(columns, 101)
        let ny = min(rows, 101)
        let points: [PlotPoint3D?] = (0..<ny).flatMap { row in
            (0..<nx).map { col in
                guard let mappedColumn = Int(exactly: (Double(columns - 1) * Double(col) / Double(max(1, nx - 1))).rounded()),
                    let mappedRow = Int(exactly: (Double(rows - 1) * Double(row) / Double(max(1, ny - 1))).rounded())
                else { return nil }
                let c = min(mappedColumn, columns - 1)
                let r = min(mappedRow, rows - 1)
                let tx = Double(c) / Double(max(1, columns - 1))
                let ty = Double(r) / Double(max(1, rows - 1))
                let x = (1 - tx) * xFrom + tx * xTo
                let y = (1 - ty) * yFrom + ty * yTo
                let z = sample(c, r, x, y)
                return z.isFinite ? PlotPoint3D(x, y, z) : nil
            }
        }
        return Self(points: points, columns: nx)
    }
}

extension SurfaceFunction {
    public func validate() throws {
        guard xFrom.isFinite, xTo.isFinite, yFrom.isFinite, yTo.isFinite,
            xFrom < xTo, yFrom < yTo
        else { throw EditError("Enter an increasing range for each axis.") }
        let formula = try Formula(expression)
        try formula.validate(SurfaceContext(x: xFrom, y: yFrom))
    }
}

private struct SurfaceContext: EvaluationContext {
    var x: Double
    var y: Double
    let row = 0
    let rowCount = 1

    func variable(_ name: String) -> Double? { name == "x" ? x : name == "y" ? y : nil }
    func column(named name: String, row: Int) -> ColumnLookup { .missing }
    func tableColumn(table: String, column: String, row: Int) -> ColumnLookup { .missing }
    func cell(i: Int, j: Int) -> Double { .nan }
}

import DavisCore
import Foundation

struct VectorEndpoints: Equatable {
    var x1: Double
    var y1: Double
    var x2: Double
    var y2: Double
}

enum VectorGeometry {
    static func endpoints(for series: Series, data: DataProvider) -> [VectorEndpoints] {
        guard case .columns(let tableID, let xID, let yID, _, _, let extra) = series.source,
            extra.count >= 2,
            let table = data.table(tableID),
            let y = table.columns.first(where: { $0.id == yID }),
            let first = table.columns.first(where: { $0.id == extra[0] }),
            let second = table.columns.first(where: { $0.id == extra[1] })
        else { return [] }
        let x = xID.flatMap { id in table.columns.first { $0.id == id } }
        guard xID == nil || x != nil else { return [] }
        let isAngleMagnitude = series.kind == .vectorsXYAM
        let rows = series.rows ?? (0..<table.rowCount)
        return rows.compactMap { row in
            guard row >= 0, row < table.rowCount,
                let y1 = value(y, row), let a = value(first, row), let b = value(second, row)
            else { return nil }
            let x1: Double
            if let x {
                guard let start = value(x, row) else { return nil }
                x1 = start
            } else {
                x1 = Double(row + 1)
            }
            let x2 = isAngleMagnitude ? x1 + b * cos(a) : a
            let y2 = isAngleMagnitude ? y1 + b * sin(a) : b
            guard x2.isFinite, y2.isFinite else { return nil }
            return VectorEndpoints(x1: x1, y1: y1, x2: x2, y2: y2)
        }
    }

    private static func value(_ column: Column, _ row: Int) -> Double? {
        guard !column.masked.contains(row),
            let value = SeriesGeometry.numericValue(column, row: row), value.isFinite
        else { return nil }
        return value
    }
}

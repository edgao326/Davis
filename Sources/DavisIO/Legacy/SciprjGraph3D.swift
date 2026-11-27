import DavisCore
import Foundation

enum SciprjGraph3D {
    static func parse(
        id: UUID, lines: [String], tables: [String: Table], matrices: Dictionary<UUID, Matrix>.Values,
        notImported: inout Set<String>
    ) -> Figure? {
        let rows = lines.map { $0.components(separatedBy: "\t") }
        func record(_ tag: String) -> [String] {
            rows.first { $0.first == tag }.map { Array($0.dropFirst()) } ?? []
        }
        let surface = record("SurfaceFunction")
        let style = record("Style")
        guard let expression = surface.first, !expression.isEmpty else { return nil }
        let source: Plot3DSource
        if expression.hasPrefix("matrix<"), expression.hasSuffix(">") {
            let name = expression.dropFirst("matrix<".count).dropLast()
            guard let matrix = matrices.first(where: { $0.name == name }) else { return nil }
            source = .matrix(matrix.id)
        } else if expression.hasSuffix("(Z)") {
            guard let columns = xyzSource(expression, tables: tables, style: style.dropFirst(2).first)
            else { return nil }
            source = columns
        } else if expression.hasSuffix("(Y)") {
            return nil
        } else {
            guard surface.count >= 5,
                let x0 = Double(surface[1]), let x1 = Double(surface[2]), x0 < x1,
                let y0 = Double(surface[3]), let y1 = Double(surface[4]), y0 < y1,
                [x0, x1, y0, y1].allSatisfy(\.isFinite)
            else { return nil }
            source = .function(SurfaceFunction(
                expression: expression, xFrom: x0, xTo: x1, yFrom: y0, yTo: y1))
        }

        var plot = Plot3D(source: source)
        let labels = record("axesLabels")
        if labels.count >= 3 {
            plot.xTitle = SciprjGraph.convertLegacyRichText(labels[0])
            plot.yTitle = SciprjGraph.convertLegacyRichText(labels[1])
            plot.zTitle = SciprjGraph.convertLegacyRichText(labels[2])
        }
        plot.showsAxes = style.first != "nocoord"
        if let legend = record("options").first { plot.showsColorLegend = legend != "0" }
        if let raw = record("zoom").first, let zoom = Double(raw), zoom.isFinite, zoom > 0 {
            plot.camera.magnify(by: zoom)
        }
        if !record("rotation").isEmpty { notImported.insert("3D plot rotation") }
        let colorMap = record("colors").dropFirst(9).first
        if let colorMap, !colorMap.isEmpty { notImported.insert("custom 3D color map") }
        if let surfaceStyle = style.dropFirst(2).first,
            ["wireframe", "hiddenline", "cones", "cross"].contains(surfaceStyle) {
            if case .columns = source {
                if ["cones", "cross"].contains(surfaceStyle) { notImported.insert("3D plot marker style") }
            } else {
                notImported.insert("3D surface rendering style")
            }
        }
        let name = rows.first?.first.flatMap { $0.isEmpty ? nil : $0 } ?? "Graph3D"
        var figure = Figure(id: id, name: name)
        if let title = record("title").first { figure.layers[0].title = SciprjGraph.convertLegacyRichText(title) }
        if let label = record("WindowLabel").first { figure.label = label }
        figure.plot3D = plot
        return figure
    }

    private static func xyzSource(
        _ association: String, tables: [String: Table], style: String?
    ) -> Plot3DSource? {
        let fields = association.components(separatedBy: ",")
        let suffixes = ["(X)", "(Y)", "(Z)"]
        guard fields.count == suffixes.count,
            zip(fields, suffixes).allSatisfy({ $0.hasSuffix($1) })
        else { return nil }
        let names = fields.map { String($0.dropLast(3)) }
        let candidates = tables.keys.filter { names[0].hasPrefix($0 + "_") }.sorted { $0.count > $1.count }
        for name in candidates {
            guard let table = tables[name] else { continue }
            let prefix = name + "_"
            let columns = names.compactMap { field in
                let column = field.hasPrefix(prefix) ? String(field.dropFirst(prefix.count)) : field
                return table.columns.first { $0.name == column }?.id
            }
            guard columns.count == 3 else { continue }
            let kind: XYZPlotStyle
            switch style {
            case "bars": kind = .bars
            case "points", "cones", "cross": kind = .scatter
            default: kind = .line
            }
            return .columns(table: table.id, x: columns[0], y: columns[1], z: columns[2], style: kind)
        }
        return nil
    }
}

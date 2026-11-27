import DavisCore
import Foundation

/// Best-effort converter from SciDAVis `<multiLayer>` / `<graph>` records
/// into a Davis `Figure` (docs/plan/part-4-learn-python-release.md M6).
enum SciprjGraph {
    static func parseMultiLayer(
        lines: [String],
        tablesByName: [String: Table],
        notImported: inout Set<String>
    ) -> Figure {
        let headerFields = (lines.first ?? "Graph1").split(separator: "\t", omittingEmptySubsequences: false)
        let name = headerFields.first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? "Graph1"

        var layers: [Layer] = []
        var i = 1
        while i < lines.count {
            if lines[i].trimmingCharacters(in: .whitespaces) == "<graph>" {
                var graphLines: [String] = []
                i += 1
                while i < lines.count && lines[i].trimmingCharacters(in: .whitespaces) != "</graph>" {
                    graphLines.append(lines[i])
                    i += 1
                }
                layers.append(parseLayer(lines: graphLines, tablesByName: tablesByName, notImported: &notImported))
            }
            i += 1
        }
        if layers.isEmpty {
            layers = [Layer(id: UUID())]
        }
        var fig = Figure(id: UUID(), name: name.isEmpty ? "Graph1" : name)
        fig.layers = layers
        return fig
    }

    private static func parseLayer(
        lines: [String],
        tablesByName: [String: Table],
        notImported: inout Set<String>
    ) -> Layer {
        var layer = Layer(id: UUID())
        layer.legend.visible = false
        var legendFields: [String]?
        var curveIDs: [UUID?] = []
        for rawLine in lines {
            let fields = rawLine.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard let tag = fields.first?.trimmingCharacters(in: .whitespaces), !tag.isEmpty else { continue }

            switch tag {
            case "PlotTitle":
                if fields.count > 1 {
                    layer.title = convertLegacyRichText(fields[1])
                }
            case "AxesTitles":
                // Order: bottom, left, top, right
                if fields.count > 1 { layer.bottom.title = convertLegacyRichText(fields[1]) }
                if fields.count > 2 { layer.left.title = convertLegacyRichText(fields[2]) }
                if fields.count > 3 { layer.top.title = convertLegacyRichText(fields[3]) }
                if fields.count > 4 { layer.right.title = convertLegacyRichText(fields[4]) }
            case "EnabledAxes":
                // Order: left, right, bottom, top
                if fields.count > 1 { layer.left.visible = (fields[1].trimmingCharacters(in: .whitespaces) == "1") }
                if fields.count > 2 { layer.right.visible = (fields[2].trimmingCharacters(in: .whitespaces) == "1") }
                if fields.count > 3 { layer.bottom.visible = (fields[3].trimmingCharacters(in: .whitespaces) == "1") }
                if fields.count > 4 { layer.top.visible = (fields[4].trimmingCharacters(in: .whitespaces) == "1") }
            case "scale":
                // scale <axis> <min> <max> <step> ... ; axis 0=left, 1=right, 2=bottom, 3=top
                if fields.count >= 4,
                    let axisIdx = Int(fields[1]),
                    let lo = Double(fields[2]),
                    let hi = Double(fields[3]),
                    lo < hi
                {
                    let step = fields.count > 4 ? (Double(fields[4]) ?? 0) : 0
                    let apply: (inout Axis) -> Void = { axis in
                        axis.autoRange = false
                        axis.min = lo
                        axis.max = hi
                        axis.majorStep = step > 0 ? step : nil
                        axis.scale = fields.count > 7 && fields[7] == "1" && lo > 0 ? .log10 : .linear
                        axis.inverted = fields.count > 8 && fields[8] == "1"
                    }
                    switch axisIdx {
                    case 0: apply(&layer.left)
                    case 1: apply(&layer.right)
                    case 2: apply(&layer.bottom)
                    case 3: apply(&layer.top)
                    default: break
                    }
                }
            case "curve":
                curveIDs.append(nil)
                if fields.count >= 4 {
                    let xRef = fields[1]
                    let yRef = fields[2]
                    let styleCode = Int(fields[3]) ?? 0
                    let (kind, unknownStyle) = mapStyle(styleCode)
                    if unknownStyle {
                        notImported.insert("curve style \(styleCode) (imported as line)")
                    }
                    if let (tableID, xCol, yCol) = resolveColumns(xRef: xRef, yRef: yRef, tablesByName: tablesByName) {
                        var s = Series(
                            id: UUID(),
                            label: yCol.name,
                            kind: kind,
                            source: .columns(
                                table: tableID, x: xCol?.id, y: yCol.id,
                                xError: nil, yError: nil, extra: []))
                        SciprjGraphStyle.applyCurve(fields, to: &s, notImported: &notImported)
                        layer.series.append(s)
                        curveIDs[curveIDs.count - 1] = s.id
                    } else {
                        notImported.insert("unresolved curve \(yRef)")
                    }
                }
            case "Legend", "<legend>":
                legendFields = fields
            case "TitleFont":
                layer.titleFont = SciprjGraphStyle.font(fields.dropFirst(), notImported: &notImported)
            case "ScaleFont0", "ScaleFont1", "ScaleFont2", "ScaleFont3",
                "AxisFont0", "AxisFont1", "AxisFont2", "AxisFont3":
                let font = SciprjGraphStyle.font(fields.dropFirst(), notImported: &notImported)
                let key: WritableKeyPath<Axis, FigureFont?> = tag.hasPrefix("Scale") ? \.titleFont : \.tickFont
                switch tag.last {
                case "0": layer.left[keyPath: key] = font
                case "1": layer.right[keyPath: key] = font
                case "2": layer.bottom[keyPath: key] = font
                case "3": layer.top[keyPath: key] = font
                default: break
                }
            default:
                break
            }
        }
        if let legendFields {
            layer.legend = SciprjGraphStyle.legend(
                legendFields, bottom: layer.bottom, left: layer.left, curveIDs: curveIDs, notImported: &notImported)
        }
        return layer
    }

    static func convertLegacyRichText(_ raw: String) -> String {
        var s = raw
        let replacements: [(String, String)] = [
            ("<b>", "**"), ("</b>", "**"),
            ("<B>", "**"), ("</B>", "**"),
            ("<i>", "*"), ("</i>", "*"),
            ("<I>", "*"), ("</I>", "*"),
            ("<sup>", "^{"), ("</sup>", "}"),
            ("<SUP>", "^{"), ("</SUP>", "}"),
            ("<sub>", "_{"), ("</sub>", "}"),
            ("<SUB>", "_{"), ("</SUB>", "}"),
        ]
        for (from, to) in replacements {
            s = s.replacingOccurrences(of: from, with: to)
        }
        // Strip any remaining HTML-like tags.
        var out = ""
        var inTag = false
        for ch in s {
            if ch == "<" {
                inTag = true
            } else if ch == ">" && inTag {
                inTag = false
            } else if !inTag {
                out.append(ch)
            }
        }
        return out.trimmingCharacters(in: .whitespaces)
    }

    private static func mapStyle(_ code: Int) -> (SeriesKind, Bool) {
        switch code {
        case 0: return (.line, false)
        case 1: return (.scatter, false)
        case 2: return (.lineSymbol, false)
        case 3: return (.columns, false)
        case 4: return (.area, false)
        case 6: return (.dropLines, false)
        case 7: return (.spline, false)
        case 8: return (.stepsHorizontal, false)
        case 10: return (.bars, false)
        case 15: return (.stepsVertical, false)
        default: return (.line, true)
        }
    }

    private static func resolveColumns(
        xRef: String, yRef: String, tablesByName: [String: Table]
    ) -> (UUID, Column?, Column)? {
        guard let (yTable, yCol) = resolveSingle(yRef, tablesByName: tablesByName) else {
            return nil
        }
        let xPair = resolveSingle(xRef, tablesByName: tablesByName)
        return (yTable.id, xPair?.1, yCol)
    }

    private static func resolveSingle(
        _ ref: String, tablesByName: [String: Table]
    ) -> (Table, Column)? {
        // Match longest known table name prefix followed by "_".
        let sortedNames = tablesByName.keys.sorted { $0.count > $1.count }
        for tname in sortedNames {
            let prefix = tname + "_"
            if ref.hasPrefix(prefix), let tbl = tablesByName[tname] {
                let colName = String(ref.dropFirst(prefix.count))
                if let col = tbl.columns.first(where: { $0.name == colName }) {
                    return (tbl, col)
                }
            }
        }
        return nil
    }
}

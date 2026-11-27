import DavisCore
import Foundation

enum SciprjGraphStyle {
    private static let palette = [
        "000000", "FF0000", "00FF00", "0000FF", "00FFFF", "FF00FF", "FFFF00", "808000",
        "000080", "800080", "800000", "008000", "008080", "0000A0", "FF8000", "8000FF",
        "FF0080", "FFFFFF", "C0C0C0", "A0A0A4", "FFFF80", "80FFFF", "FF80FF", "808080",
    ]

    private static let symbols: [SymbolShape] = [
        .none, .circle, .square, .diamond, .triangleUp, .triangleDown, .triangleUp,
        .triangleLeft, .triangleRight, .plus, .cross, .horizontalLine, .verticalLine, .starLines, .star, .hexagon,
    ]

    private static let dashes: [DashStyle] = [.solid, .dashed, .dotted, .dashDot]

    private static func color(_ raw: String) -> RGBA? {
        if raw.hasPrefix("#") {
            let hex = raw.dropFirst()
            if hex.count == 8 { return RGBA(hex: String(hex.dropFirst(2)) + hex.prefix(2)) }
            return RGBA(hex: raw)
        }
        guard let value = UInt32(raw) else { return nil }
        if value < palette.count { return RGBA(hex: palette[Int(value)]) }
        let rgba = (value << 8) | (value >> 24)
        return RGBA(hex: String(format: "%08X", rgba))
    }

    static func applyCurve(_ fields: [String], to series: inout Series, notImported: inout Set<String>) {
        guard fields.count >= 15 else { return }
        if let lineColor = color(fields[5]) { series.style.line.color = lineColor }
        if let dash = Int(fields[6]) {
            if dashes.indices.contains(dash) { series.style.line.dash = dashes[dash] }
            else if dash == -1 { series.style.line.visible = false }
            else { notImported.insert("curve dash pattern") }
        }
        if let width = Double(fields[7]), width.isFinite, width >= 0 {
            series.style.line.width = width == 0 ? 1 : width
        }
        if let size = Double(fields[8]), size.isFinite, size >= 0 {
            series.style.symbol.size = size
        }
        if let index = Int(fields[9]), symbols.indices.contains(index) {
            series.style.symbol.shape = symbols[index]
            series.style.symbol.visible = symbols[index] != .none
            if series.kind == .line && symbols[index] != .none { series.kind = .lineSymbol }
        } else {
            notImported.insert("curve symbol shape")
        }
        if let edge = color(fields[10]) { series.style.symbol.edge = edge }
        if fields[11] == "-1" { series.style.symbol.fill = RGBA(0, 0, 0, 0) }
        else if let fill = color(fields[11]) { series.style.symbol.fill = fill }
        switch series.style.symbol.shape {
        case .plus, .cross, .horizontalLine, .verticalLine, .starLines:
            series.style.symbol.fill = series.style.symbol.edge
        default: break
        }
        let code = Int(fields[3]) ?? 0
        let width = code >= 0 && code <= 2 && fields.count >= 16 ? Double(fields[15]) : nil
        let edgeWidth = width ?? series.style.line.width
        series.style.symbol.edgeWidth = edgeWidth.isFinite && edgeWidth > 0 ? edgeWidth : 1

        if fields[12] == "1", let fill = color(fields[13]) {
            series.style.fill.visible = true
            series.style.fill.color = fill
            series.style.fill.opacity = 1
            if fields[14] != "0" { notImported.insert("curve fill pattern") }
        }
        if fields.count >= 20 {
            let axisIndex = fields.count - 5
            if fields[axisIndex] == "3" { series.xAxis = .top }
            if fields[axisIndex + 1] == "1" { series.yAxis = .right }
            if fields.last == "0" { series.visible = false }
        }
    }

    static func font(_ fields: ArraySlice<String>, notImported: inout Set<String>) -> FigureFont? {
        let values = Array(fields.prefix(6))
        guard values.count >= 2, !values[0].isEmpty,
            let size = Double(values[1]), size.isFinite, size > 0
        else {
            notImported.insert("invalid plot font")
            return nil
        }
        let weight = values.count > 2 ? (Int(values[2]) ?? 50) : 50
        if values.dropFirst(4).contains("1") { notImported.insert("plot font underline or strikeout") }
        let family: String
        switch values[0] {
        case "Sans Serif": family = "Helvetica Neue"
        case "Serif": family = "Times New Roman"
        case "Monospace": family = "Menlo"
        default: family = values[0]
        }
        return FigureFont(
            family: family, size: size, bold: weight > 99 ? weight >= 600 : weight >= 63,
            italic: values.count > 3 && values[3] == "1")
    }

    static func legend(
        _ fields: [String], bottom: Axis, left: Axis, curveIDs: [UUID?], notImported: inout Set<String>
    ) -> Legend {
        var legend = Legend()
        if fields.count > 2,
            let x = fraction(fields[1], on: bottom), let y = fraction(fields[2], on: left)
        {
            legend.position = .custom(x: x, y: y)
        } else {
            notImported.insert("legend position")
        }
        legend.font = font(fields.dropFirst(3), notImported: &notImported)
        if fields.count > 9 { legend.textColor = color(fields[9]) }
        if fields.count > 10 { legend.framed = fields[10] == "1" || fields[10] == "2" }
        if fields.count > 13, var background = color(fields[12]), let alpha = UInt8(fields[13]) {
            background.alpha = Double(alpha) / 255
            legend.background = background
        }
        if fields.count > 11, fields[11] != "0" { notImported.insert("rotated legend") }
        if fields.count > 10, fields[10] == "2" { notImported.insert("legend shadow") }

        var labels: [UUID: String] = [:]
        for field in fields.dropFirst(14) {
            let row = field.replacingOccurrences(of: "</legend>", with: "").trimmingCharacters(in: .whitespaces)
            if row.isEmpty { continue }
            guard row.hasPrefix("\\c{"), let end = row.firstIndex(of: "}"),
                let number = Int(row.dropFirst(3).prefix(upTo: end)), number > 0,
                number <= curveIDs.count, let id = curveIDs[number - 1]
            else {
                notImported.insert("custom legend text")
                continue
            }
            labels[id] = SciprjGraph.convertLegacyRichText(String(row[row.index(after: end)...]))
        }
        if !labels.isEmpty { legend.labels = labels }
        return legend
    }

    private static func fraction(_ value: String, on axis: Axis) -> Double? {
        guard !axis.autoRange, let value = Double(value), value.isFinite else { return nil }
        let position: Double
        if axis.scale == .log10 {
            guard value > 0 else { return nil }
            position = (log10(value) - log10(axis.min)) / (log10(axis.max) - log10(axis.min))
        } else {
            position = (value - axis.min) / (axis.max - axis.min)
        }
        guard position.isFinite else { return nil }
        return axis.inverted ? 1 - position : position
    }
}

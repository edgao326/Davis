import CoreGraphics
import DavisCore
import Foundation

extension SceneBuilder {
    static func appendLegend(
        layer: Layer, layout: LayerLayout, figure: Figure, data: DataProvider, theme: FigureTheme,
        into items: inout [SceneItem]
    ) {
        guard layer.legend.visible else { return }
        if let pieSeries = layer.series.first(where: { $0.visible && $0.kind == .pie }) {
            appendPieLegend(
                series: pieSeries, layer: layer, layout: layout, figure: figure,
                data: data, theme: theme, into: &items)
            return
        }
        let entries = layer.series.filter { $0.visible && (!$0.label.isEmpty || layer.legend.labels?[$0.id] != nil) }
        guard !entries.isEmpty else { return }

        let fontSize = layer.legend.font?.size ?? figure.baseFontSize
        let sampleW = CGFloat(theme.legendSample)
        let sampleGap: CGFloat = 6
        let rowGap = CGFloat(theme.legendRowGap)
        let inset = CGFloat(theme.legendInset)
        let pad: CGFloat = layer.legend.framed ? 6 : 2

        let blocks = entries.map {
            LabelMarkup.parse(
                layer.legend.labels?[$0.id] ?? $0.label, font: layer.legend.font,
                fontSize: fontSize, fontFamily: figure.fontFamily, color: layer.legend.textColor ?? theme.ink)
        }
        let metrics = blocks.map { TextMeasurer.measure($0) }
        let rowHeight = max(CGFloat(fontSize) + 2, metrics.map { CGFloat($0.height) }.max() ?? 12)
        let maxLabelW = metrics.map { CGFloat($0.width) }.max() ?? 20
        let boxW = pad * 2 + sampleW + sampleGap + maxLabelW
        let boxH = pad * 2 + CGFloat(entries.count) * rowHeight + CGFloat(max(0, entries.count - 1)) * rowGap

        let plot = layout.plotRect
        let origin: CGPoint
        switch layer.legend.position {
        case .topRight:
            origin = CGPoint(x: plot.maxX - inset - boxW, y: plot.maxY - inset - boxH)
        case .topLeft:
            origin = CGPoint(x: plot.minX + inset, y: plot.maxY - inset - boxH)
        case .bottomLeft:
            origin = CGPoint(x: plot.minX + inset, y: plot.minY + inset)
        case .bottomRight:
            origin = CGPoint(x: plot.maxX - inset - boxW, y: plot.minY + inset)
        case .custom(let nx, let ny):
            origin = CGPoint(
                x: plot.minX + CGFloat(nx) * plot.width,
                y: plot.minY + CGFloat(ny) * plot.height - boxH)
        }

        let boxRect = CGRect(origin: origin, size: CGSize(width: boxW, height: boxH))
        if layer.legend.framed || layer.legend.background != nil {
            items.append(
                SceneItem(
                    element: .legend(layer: layer.id),
                    shape: .path(.rect(boxRect)),
                    stroke: layer.legend.framed ? StrokeStyle(color: theme.ink, width: 0.5) : nil,
                    fill: layer.legend.background ?? figure.background))
        }

        for (index, (series, block)) in zip(entries, blocks).enumerated() {
            let rowTop = boxRect.maxY - pad - CGFloat(index) * (rowHeight + rowGap)
            let midY = rowTop - rowHeight / 2
            let sampleLeft = boxRect.minX + pad
            let sampleMidX = sampleLeft + sampleW / 2
            let sampleRight = sampleLeft + sampleW

            appendLegendSample(
                series: series, layerID: layer.id,
                left: sampleLeft, midX: sampleMidX, right: sampleRight, midY: midY,
                rowHeight: rowHeight, into: &items)

            items.append(
                SceneItem(
                    element: .legend(layer: layer.id),
                    shape: .text(
                        block,
                        anchor: CGPoint(x: sampleRight + sampleGap, y: midY),
                        alignment: TextAlignment(horizontal: .leading, vertical: .middle),
                        angle: 0)))
        }
    }

    private static func appendLegendSample(
        series: Series, layerID: UUID,
        left: CGFloat, midX: CGFloat, right: CGFloat, midY: CGFloat,
        rowHeight: CGFloat, into items: inout [SceneItem]
    ) {
        switch series.kind {
        case .columns, .bars, .histogram, .area, .box, .pie:
            let swatchH = min(8, rowHeight * 0.6)
            let rect = CGRect(x: left + 2, y: midY - swatchH / 2, width: right - left - 4, height: swatchH)
            let color = series.style.fill.visible ? series.style.fill.color : series.style.line.color
            items.append(
                SceneItem(
                    element: .legend(layer: layerID),
                    shape: .path(.rect(rect)),
                    fill: color))

        default:
            let hasLine = series.kind != .scatter && series.style.line.visible
            let hasSymbol = (series.kind == .scatter || series.kind == .lineSymbol)
                && series.style.symbol.visible && series.style.symbol.shape != .none
            if hasLine {
                let linePath = ScenePath.line(from: CGPoint(x: left, y: midY), to: CGPoint(x: right, y: midY))
                items.append(
                    SceneItem(
                        element: .legend(layer: layerID),
                        shape: .path(linePath),
                        stroke: StrokeStyle(
                            color: series.style.line.color, width: series.style.line.width,
                            dash: series.style.line.dash)))
            }
            if hasSymbol {
                let sym = series.style.symbol
                let symPath = Symbols.path(for: sym.shape, at: CGPoint(x: midX, y: midY), size: CGFloat(sym.size))
                let (stroke, fill) = Symbols.paint(for: sym)
                items.append(
                    SceneItem(
                        element: .legend(layer: layerID),
                        shape: .path(symPath),
                        stroke: stroke,
                        fill: fill))
            }
        }
    }

    private static func appendPieLegend(
        series: Series, layer: Layer, layout: LayerLayout, figure: Figure,
        data: DataProvider, theme: FigureTheme, into items: inout [SceneItem]
    ) {
        let slices = PieGeometry.slices(for: series, data: data)
        guard !slices.isEmpty else { return }
        let fontSize = max(7, figure.baseFontSize - 1)
        let swatch: CGFloat = 8
        let gap: CGFloat = 5
        let rowGap = CGFloat(theme.legendRowGap)
        let inset = CGFloat(theme.legendInset)
        let blocks = slices.map {
            LabelMarkup.parse($0.label, fontSize: fontSize, fontFamily: figure.fontFamily, color: theme.ink)
        }
        let metrics = blocks.map { TextMeasurer.measure($0) }
        let rowH = max(CGFloat(fontSize) + 2, metrics.map { CGFloat($0.height) }.max() ?? 10)
        let maxW = metrics.map { CGFloat($0.width) }.max() ?? 16
        let boxW = swatch + gap + maxW + 4
        let boxH = CGFloat(slices.count) * rowH + CGFloat(max(0, slices.count - 1)) * rowGap + 4
        let plot = layout.plotRect
        let origin = CGPoint(x: plot.maxX - inset - boxW, y: plot.maxY - inset - boxH)
        for (idx, block) in blocks.enumerated() {
            let midY = origin.y + boxH - 2 - CGFloat(idx) * (rowH + rowGap) - rowH / 2
            let color = theme.seriesColors[idx % theme.seriesColors.count]
            let swRect = CGRect(x: origin.x + 2, y: midY - swatch / 2, width: swatch, height: swatch)
            items.append(SceneItem(element: .legend(layer: layer.id), shape: .path(.rect(swRect)), fill: color))
            items.append(
                SceneItem(
                    element: .legend(layer: layer.id),
                    shape: .text(
                        block,
                        anchor: CGPoint(x: origin.x + 2 + swatch + gap, y: midY),
                        alignment: TextAlignment(horizontal: .leading, vertical: .middle),
                        angle: 0)))
        }
    }
}

import CoreGraphics
import DavisCore
import Foundation

extension SceneBuilder {
    static func appendLegend(
        layer: Layer, layout: LayerLayout, figure: Figure, theme: FigureTheme,
        into items: inout [SceneItem]
    ) {
        guard layer.legend.visible else { return }
        let entries = layer.series.filter { $0.visible && !$0.label.isEmpty }
        guard !entries.isEmpty else { return }

        let fontSize = figure.baseFontSize
        let sampleW = CGFloat(theme.legendSample)
        let sampleGap: CGFloat = 6
        let rowGap = CGFloat(theme.legendRowGap)
        let inset = CGFloat(theme.legendInset)
        let pad: CGFloat = layer.legend.framed ? 6 : 2

        let blocks = entries.map {
            LabelMarkup.parse($0.label, fontSize: fontSize, fontFamily: figure.fontFamily, color: theme.ink)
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
        if layer.legend.framed {
            items.append(
                SceneItem(
                    element: .legend(layer: layer.id),
                    shape: .path(.rect(boxRect)),
                    stroke: StrokeStyle(color: theme.ink, width: 0.5),
                    fill: figure.background))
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
                let strokeOnly = Symbols.isStrokeOnly(sym.shape)
                let symPath = Symbols.path(for: sym.shape, at: CGPoint(x: midX, y: midY), size: CGFloat(sym.size))
                items.append(
                    SceneItem(
                        element: .legend(layer: layerID),
                        shape: .path(symPath),
                        stroke: strokeOnly ? StrokeStyle(color: sym.fill, width: max(1, sym.edgeWidth)) : nil,
                        fill: strokeOnly ? nil : sym.fill))
            }
        }
    }
}

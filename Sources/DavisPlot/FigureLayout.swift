import CoreGraphics
import DavisCore
import DavisNumerics
import Foundation

/// Resolved layout of one layer: ticks, titles, margins, plot rectangle, and scale maps.
public struct LayerLayout {
    public var layerID: UUID
    public var frameRect: CGRect
    public var plotRect: CGRect
    public var bottomTicks: ResolvedAxisTicks
    public var leftTicks: ResolvedAxisTicks
    public var topTicks: ResolvedAxisTicks
    public var rightTicks: ResolvedAxisTicks
    public var bottomMap: ScaleMap
    public var leftMap: ScaleMap
    public var topMap: ScaleMap
    public var rightMap: ScaleMap
}

/// Computes layer frames, automatic axis ranges, ticks, measured margins, and plot rectangles
/// (part-3 M1, architecture §11).
public enum FigureLayout {
    public static let tickToLabelGap: CGFloat = 4
    public static let labelToTitleGap: CGFloat = 6
    public static let pagePadding: CGFloat = 12

    private struct Margins {
        var left: CGFloat
        var right: CGFloat
        var bottom: CGFloat
        var top: CGFloat
    }

    public static func compute(_ figure: Figure, data: DataProvider) -> [LayerLayout] {
        compute(figure, data: data, theme: FigureTheme.named(figure.themeName))
    }

    public static func compute(
        _ figure: Figure, data: DataProvider, theme: FigureTheme
    ) -> [LayerLayout] {
        let pageSize = CGSize(width: figure.width, height: figure.height)
        let tickFontSize = figure.baseFontSize
        let titleFontSize = figure.baseFontSize + 1
        let layerTitleFontSize = figure.baseFontSize + 2
        let majorTick = CGFloat(theme.majorTickLength)

        var frames: [CGRect] = []
        var ranges: [(bottom: (Double, Double), left: (Double, Double), top: (Double, Double), right: (Double, Double))] = []
        var ticksList: [(bottom: ResolvedAxisTicks, left: ResolvedAxisTicks, top: ResolvedAxisTicks, right: ResolvedAxisTicks)] = []
        var marginsList: [Margins] = []

        for layer in figure.layers {
            let f = CGRect(
                x: layer.frame.x * pageSize.width,
                y: layer.frame.y * pageSize.height,
                width: layer.frame.width * pageSize.width,
                height: layer.frame.height * pageSize.height)
            frames.append(f)

            let bRange = resolveRange(axis: layer.bottom, layer: layer, horizontal: .bottom, data: data)
            let lRange = resolveRange(axis: layer.left, layer: layer, vertical: .left, data: data)
            let tRange = resolveRange(axis: layer.top, layer: layer, horizontal: .top, data: data)
            let rRange = resolveRange(axis: layer.right, layer: layer, vertical: .right, data: data)
            ranges.append((bRange, lRange, tRange, rRange))

            let bTicks = AxisTicks.resolve(
                axis: layer.bottom, min: bRange.0, max: bRange.1,
                fontSize: tickFontSize, fontFamily: figure.fontFamily, data: data)
            let lTicks = AxisTicks.resolve(
                axis: layer.left, min: lRange.0, max: lRange.1,
                fontSize: tickFontSize, fontFamily: figure.fontFamily, data: data)
            let tTicks = AxisTicks.resolve(
                axis: layer.top, min: tRange.0, max: tRange.1,
                fontSize: tickFontSize, fontFamily: figure.fontFamily, data: data)
            let rTicks = AxisTicks.resolve(
                axis: layer.right, min: rRange.0, max: rRange.1,
                fontSize: tickFontSize, fontFamily: figure.fontFamily, data: data)
            ticksList.append((bTicks, lTicks, tTicks, rTicks))

            let m = computeMargins(
                layer: layer, figure: figure,
                bTicks: bTicks, lTicks: lTicks, tTicks: tTicks, rTicks: rTicks,
                titleFontSize: titleFontSize, layerTitleFontSize: layerTitleFontSize,
                majorTick: majorTick)
            marginsList.append(m)
        }

        if figure.alignPlotAreas, figure.layers.count > 1 {
            alignMargins(&marginsList, frames: frames)
        }

        var layouts: [LayerLayout] = []
        for idx in figure.layers.indices {
            let layer = figure.layers[idx]
            let f = frames[idx]
            let m = marginsList[idx]
            let plotW = max(10, f.width - m.left - m.right)
            let plotH = max(10, f.height - m.bottom - m.top)
            let plotRect = CGRect(
                x: f.minX + m.left, y: f.minY + m.bottom,
                width: plotW, height: plotH)

            let r = ranges[idx]
            let t = ticksList[idx]
            layouts.append(
                LayerLayout(
                    layerID: layer.id,
                    frameRect: f,
                    plotRect: plotRect,
                    bottomTicks: t.bottom,
                    leftTicks: t.left,
                    topTicks: t.top,
                    rightTicks: t.right,
                    bottomMap: ScaleMap(
                        scale: layer.bottom.scale, domainMin: r.bottom.0, domainMax: r.bottom.1,
                        rangeMin: plotRect.minX, rangeMax: plotRect.maxX,
                        inverted: layer.bottom.inverted),
                    leftMap: ScaleMap(
                        scale: layer.left.scale, domainMin: r.left.0, domainMax: r.left.1,
                        rangeMin: plotRect.minY, rangeMax: plotRect.maxY,
                        inverted: layer.left.inverted),
                    topMap: ScaleMap(
                        scale: layer.top.scale, domainMin: r.top.0, domainMax: r.top.1,
                        rangeMin: plotRect.minX, rangeMax: plotRect.maxX,
                        inverted: layer.top.inverted),
                    rightMap: ScaleMap(
                        scale: layer.right.scale, domainMin: r.right.0, domainMax: r.right.1,
                        rangeMin: plotRect.minY, rangeMax: plotRect.maxY,
                        inverted: layer.right.inverted)))
        }
        return layouts
    }

    private static func computeMargins(
        layer: Layer, figure: Figure,
        bTicks: ResolvedAxisTicks, lTicks: ResolvedAxisTicks,
        tTicks: ResolvedAxisTicks, rTicks: ResolvedAxisTicks,
        titleFontSize: Double, layerTitleFontSize: Double, majorTick: CGFloat
    ) -> Margins {
        func outTick(_ axis: Axis) -> CGFloat {
            guard axis.visible else { return 0 }
            switch axis.tickDirection {
            case .out, .both: return majorTick
            case .in, .none: return 0
            }
        }
        func titleHeight(
            _ title: String, suffix: String?, font: FigureFont?, size: Double, bold: Bool = false
        ) -> CGFloat {
            let full = combinedTitle(title, suffix: suffix)
            guard !full.isEmpty else { return 0 }
            let block = LabelMarkup.parse(
                full, font: font, fontSize: size, fontFamily: figure.fontFamily, bold: bold)
            return CGFloat(TextMeasurer.measure(block).height)
        }

        let layerTitleHeight = titleHeight(
            layer.title, suffix: nil, font: layer.titleFont, size: layerTitleFontSize, bold: true)
        let layerTitleMargin = layerTitleHeight > 0 ? labelToTitleGap + layerTitleHeight : 0
        if isPieOnly(layer) {
            return Margins(
                left: pagePadding, right: pagePadding, bottom: pagePadding, top: pagePadding + layerTitleMargin)
        }

        // Bottom margin
        var bottom = pagePadding
        if layer.bottom.visible {
            bottom += outTick(layer.bottom)
            if layer.bottom.labelsVisible, !bTicks.labels.isEmpty {
                bottom += tickToLabelGap + tickLabelExtent(bTicks.labels, axis: layer.bottom, position: .bottom)
            }
            let th = titleHeight(layer.bottom.title, suffix: bTicks.titleSuffix, font: layer.bottom.titleFont, size: titleFontSize)
            if th > 0 { bottom += labelToTitleGap + th }
        }

        // Left margin
        var left = pagePadding
        if layer.left.visible {
            left += outTick(layer.left)
            if layer.left.labelsVisible, !lTicks.labels.isEmpty {
                left += tickToLabelGap + tickLabelExtent(lTicks.labels, axis: layer.left, position: .left)
            }
            let th = titleHeight(layer.left.title, suffix: lTicks.titleSuffix, font: layer.left.titleFont, size: titleFontSize)
            if th > 0 { left += labelToTitleGap + th }
        }

        // Right margin
        var right = pagePadding
        if layer.right.visible {
            right += outTick(layer.right)
            if layer.right.labelsVisible, !rTicks.labels.isEmpty {
                right += tickToLabelGap + tickLabelExtent(rTicks.labels, axis: layer.right, position: .right)
            }
            let th = titleHeight(layer.right.title, suffix: rTicks.titleSuffix, font: layer.right.titleFont, size: titleFontSize)
            if th > 0 { right += labelToTitleGap + th }
        } else if layer.bottom.visible, layer.bottom.labelsVisible, let last = bTicks.labels.last {
            // Room for the right half of the rightmost bottom tick label.
            right = max(right, CGFloat(TextMeasurer.measure(last).width) / 2 + pagePadding)
        }

        // Top margin
        var top = pagePadding
        if layer.top.visible {
            top += outTick(layer.top)
            if layer.top.labelsVisible, !tTicks.labels.isEmpty {
                top += tickToLabelGap + tickLabelExtent(tTicks.labels, axis: layer.top, position: .top)
            }
            let th = titleHeight(layer.top.title, suffix: tTicks.titleSuffix, font: layer.top.titleFont, size: titleFontSize)
            if th > 0 { top += labelToTitleGap + th }
        } else if layer.left.visible, layer.left.labelsVisible, let last = lTicks.labels.last {
            top = max(top, CGFloat(TextMeasurer.measure(last).height) / 2 + pagePadding)
        }
        top += layerTitleMargin

        let hasColorBar = layer.series.contains {
            $0.visible && ($0.kind == .heatmap || $0.kind == .grayscale || $0.kind == .contourFilled)
        }
        if hasColorBar {
            right = max(right, 52)
        }
        return Margins(left: left, right: right, bottom: bottom, top: top)
    }

    static func tickLabelExtent(_ labels: [TextBlock], axis: Axis, position: AxisPosition) -> CGFloat {
        labels.filter { !$0.isEmpty }.map { block in
            let bounds = TextMeasurer.boundingBox(
                block, anchor: .zero, alignment: tickLabelAlignment(position), angle: axis.labelRotation * .pi / 180)
            switch position {
            case .bottom: return -bounds.minY
            case .top: return bounds.maxY
            case .left: return -bounds.minX
            case .right: return bounds.maxX
            }
        }.max() ?? 0
    }

    static func tickLabelAlignment(_ position: AxisPosition) -> TextAlignment {
        switch position {
        case .bottom: return TextAlignment(horizontal: .center, vertical: .top)
        case .top: return TextAlignment(horizontal: .center, vertical: .bottom)
        case .left: return TextAlignment(horizontal: .trailing, vertical: .middle)
        case .right: return TextAlignment(horizontal: .leading, vertical: .middle)
        }
    }

    static func isPieOnly(_ layer: Layer) -> Bool {
        let visible = layer.series.filter(\.visible)
        return !visible.isEmpty && visible.allSatisfy { $0.kind == .pie }
    }

    private static func alignMargins(_ margins: inout [Margins], frames: [CGRect]) {
        for i in margins.indices {
            for j in margins.indices where i != j {
                if abs(frames[i].minX - frames[j].minX) < 2 {
                    let shared = max(margins[i].left, margins[j].left)
                    margins[i].left = shared
                    margins[j].left = shared
                }
                if abs(frames[i].maxX - frames[j].maxX) < 2 {
                    let shared = max(margins[i].right, margins[j].right)
                    margins[i].right = shared
                    margins[j].right = shared
                }
                if abs(frames[i].minY - frames[j].minY) < 2 {
                    let shared = max(margins[i].bottom, margins[j].bottom)
                    margins[i].bottom = shared
                    margins[j].bottom = shared
                }
                if abs(frames[i].maxY - frames[j].maxY) < 2 {
                    let shared = max(margins[i].top, margins[j].top)
                    margins[i].top = shared
                    margins[j].top = shared
                }
            }
        }
    }

    public static func combinedTitle(_ title: String, suffix: String?) -> String {
        guard let suffix, !suffix.isEmpty else { return title }
        if title.isEmpty {
            return suffix.trimmingCharacters(in: CharacterSet(charactersIn: "()"))
        }
        return "\(title) \(suffix)"
    }
}

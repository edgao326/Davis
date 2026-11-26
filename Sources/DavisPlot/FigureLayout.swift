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
    public static let pagePadding: CGFloat = 8

    private struct Margins {
        var left: CGFloat
        var right: CGFloat
        var bottom: CGFloat
        var top: CGFloat
    }

    public static func compute(
        _ figure: Figure, data: DataProvider, theme: FigureTheme = .plain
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
        func maxWidth(_ labels: [TextBlock]) -> CGFloat {
            labels.map { CGFloat(TextMeasurer.measure($0).width) }.max() ?? 0
        }
        func maxHeight(_ labels: [TextBlock]) -> CGFloat {
            labels.map { CGFloat(TextMeasurer.measure($0).height) }.max() ?? 0
        }
        func titleHeight(_ title: String, suffix: String?, size: Double, bold: Bool = false) -> CGFloat {
            let full = combinedTitle(title, suffix: suffix)
            guard !full.isEmpty else { return 0 }
            let block = LabelMarkup.parse(
                full, fontSize: size, fontFamily: figure.fontFamily, bold: bold)
            return CGFloat(TextMeasurer.measure(block).height)
        }

        // Bottom margin
        var bottom = pagePadding
        if layer.bottom.visible {
            bottom += outTick(layer.bottom)
            if layer.bottom.labelsVisible, !bTicks.labels.isEmpty {
                bottom += tickToLabelGap + maxHeight(bTicks.labels)
            }
            let th = titleHeight(layer.bottom.title, suffix: bTicks.titleSuffix, size: titleFontSize)
            if th > 0 { bottom += labelToTitleGap + th }
        }

        // Left margin
        var left = pagePadding
        if layer.left.visible {
            left += outTick(layer.left)
            if layer.left.labelsVisible, !lTicks.labels.isEmpty {
                left += tickToLabelGap + maxWidth(lTicks.labels)
            }
            let th = titleHeight(layer.left.title, suffix: lTicks.titleSuffix, size: titleFontSize)
            if th > 0 { left += labelToTitleGap + th }
        }

        // Right margin
        var right = pagePadding
        if layer.right.visible {
            right += outTick(layer.right)
            if layer.right.labelsVisible, !rTicks.labels.isEmpty {
                right += tickToLabelGap + maxWidth(rTicks.labels)
            }
            let th = titleHeight(layer.right.title, suffix: rTicks.titleSuffix, size: titleFontSize)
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
                top += tickToLabelGap + maxHeight(tTicks.labels)
            }
            let th = titleHeight(layer.top.title, suffix: tTicks.titleSuffix, size: titleFontSize)
            if th > 0 { top += labelToTitleGap + th }
        } else if layer.left.visible, layer.left.labelsVisible, let last = lTicks.labels.last {
            top = max(top, CGFloat(TextMeasurer.measure(last).height) / 2 + pagePadding)
        }
        if !layer.title.isEmpty {
            let lh = titleHeight(layer.title, suffix: nil, size: layerTitleFontSize, bold: true)
            top += labelToTitleGap + lh
        }

        return Margins(left: left, right: right, bottom: bottom, top: top)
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

    private static func resolveRange(
        axis: Axis, layer: Layer, horizontal: HorizontalAxis, data: DataProvider
    ) -> (Double, Double) {
        if !axis.autoRange { return (axis.min, axis.max) }
        var lo = Double.infinity
        var hi = -Double.infinity
        for s in layer.series where s.visible && s.xAxis == horizontal {
            switch s.source {
            case .columns(let tid, let xid, let yid, let xErrID, _, _):
                guard let table = data.table(tid) else { continue }
                let yCount = table.rowCount
                let rowRange = s.rows ?? (0..<yCount)
                let xVals = xid.flatMap { id in table.columns.first(where: { $0.id == id }) }
                let xErr = xErrID.flatMap { id in table.columns.first(where: { $0.id == id }) }
                let yCol = table.columns.first(where: { $0.id == yid })
                for r in rowRange where r >= 0 && r < yCount {
                    if yCol?.masked.contains(r) == true { continue }
                    let xv = numericValue(xVals, row: r) ?? Double(r + 1)
                    if !xv.isFinite { continue }
                    let e = abs(numericValue(xErr, row: r) ?? 0)
                    includeValue(xv - e, scale: axis.scale, lo: &lo, hi: &hi)
                    includeValue(xv + e, scale: axis.scale, lo: &lo, hi: &hi)
                }
            case .function(let fn):
                switch fn {
                case .cartesian(_, let from, let to, _):
                    includeValue(from, scale: axis.scale, lo: &lo, hi: &hi)
                    includeValue(to, scale: axis.scale, lo: &lo, hi: &hi)
                default: break
                }
            case .matrix(let mid):
                if let m = data.matrix(mid) {
                    includeValue(m.xFrom, scale: axis.scale, lo: &lo, hi: &hi)
                    includeValue(m.xTo, scale: axis.scale, lo: &lo, hi: &hi)
                }
            }
        }
        return finalizeRange(lo: lo, hi: hi, axis: axis)
    }

    private static func resolveRange(
        axis: Axis, layer: Layer, vertical: VerticalAxis, data: DataProvider
    ) -> (Double, Double) {
        if !axis.autoRange { return (axis.min, axis.max) }
        var lo = Double.infinity
        var hi = -Double.infinity
        for s in layer.series where s.visible && s.yAxis == vertical {
            switch s.source {
            case .columns(let tid, _, let yid, _, let yErrID, _):
                guard let table = data.table(tid),
                    let yCol = table.columns.first(where: { $0.id == yid })
                else { continue }
                let rowRange = s.rows ?? (0..<table.rowCount)
                let yErr = yErrID.flatMap { id in table.columns.first(where: { $0.id == id }) }
                for r in rowRange where r >= 0 && r < table.rowCount {
                    if yCol.masked.contains(r) { continue }
                    guard let yv = numericValue(yCol, row: r), yv.isFinite else { continue }
                    let e = abs(numericValue(yErr, row: r) ?? 0)
                    includeValue(yv - e, scale: axis.scale, lo: &lo, hi: &hi)
                    includeValue(yv + e, scale: axis.scale, lo: &lo, hi: &hi)
                }
            case .matrix(let mid):
                if let m = data.matrix(mid) {
                    includeValue(m.yFrom, scale: axis.scale, lo: &lo, hi: &hi)
                    includeValue(m.yTo, scale: axis.scale, lo: &lo, hi: &hi)
                }
            case .function(let fn):
                for pt in FunctionSampler.sample(fn) {
                    includeValue(pt.y, scale: axis.scale, lo: &lo, hi: &hi)
                }
            }
        }
        return finalizeRange(lo: lo, hi: hi, axis: axis)
    }

    private static func includeValue(
        _ value: Double, scale: AxisScale, lo: inout Double, hi: inout Double
    ) {
        guard value.isFinite else { return }
        if scale == .log10 && value <= 0 { return }
        if value < lo { lo = value }
        if value > hi { hi = value }
    }

    private static func finalizeRange(lo: Double, hi: Double, axis: Axis) -> (Double, Double) {
        guard lo.isFinite, hi.isFinite else {
            return axis.scale == .log10 ? (1, 100) : (axis.min, axis.max)
        }
        if axis.scale == .log10 {
            let lowDec = floor(log10(max(lo, 1e-300)))
            let highDec = ceil(log10(max(hi, 1e-300)))
            let adjustedHigh = highDec <= lowDec ? lowDec + 1 : highDec
            return (pow(10.0, lowDec), pow(10.0, adjustedHigh))
        }
        return Ticks.niceRange(min: lo, max: hi)
    }

    private static func numericValue(_ col: Column?, row: Int) -> Double? {
        guard let col else { return nil }
        switch col.values {
        case .number(let arr) where row < arr.count:
            return arr[row].isNaN ? nil : arr[row]
        case .date(let arr) where row < arr.count:
            return arr[row].isNaN ? nil : arr[row]
        default:
            return nil
        }
    }
}

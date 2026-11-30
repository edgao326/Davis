import CoreGraphics
import DavisCore
import Foundation

extension SceneBuilder {
    static func appendAxesAndGrids(
        layer: Layer, layout: LayerLayout, figure: Figure, theme: FigureTheme,
        into items: inout [SceneItem]
    ) {
        let plot = layout.plotRect
        let majorLen = CGFloat(theme.majorTickLength)
        let minorLen = CGFloat(theme.minorTickLength)
        let titleFontSize = figure.baseFontSize + 1

        // 1. Grids (drawn behind axes and data, clipped to plotRect).
        appendGrid(
            axis: layer.bottom, ticks: layout.bottomTicks, map: layout.bottomMap,
            position: .bottom, layerID: layer.id, plot: plot, into: &items)
        appendGrid(
            axis: layer.left, ticks: layout.leftTicks, map: layout.leftMap,
            position: .left, layerID: layer.id, plot: plot, into: &items)

        // 2. Bottom axis.
        if layer.bottom.visible {
            appendHorizontalAxis(
                axis: layer.bottom, ticks: layout.bottomTicks, map: layout.bottomMap,
                position: .bottom, y: plot.minY, plot: plot,
                majorLen: majorLen, minorLen: minorLen,
                titleFontSize: titleFontSize, figure: figure, layerID: layer.id,
                drawLabels: layer.bottom.labelsVisible, into: &items)
        }

        // 3. Left axis.
        if layer.left.visible {
            appendVerticalAxis(
                axis: layer.left, ticks: layout.leftTicks, map: layout.leftMap,
                position: .left, x: plot.minX, plot: plot,
                majorLen: majorLen, minorLen: minorLen,
                titleFontSize: titleFontSize, figure: figure, layerID: layer.id,
                drawLabels: layer.left.labelsVisible, into: &items)
        }

        // 4. Top axis (explicitly visible, or mirrored when frameStyle == .boxed).
        if layer.top.visible {
            appendHorizontalAxis(
                axis: layer.top, ticks: layout.topTicks, map: layout.topMap,
                position: .top, y: plot.maxY, plot: plot,
                majorLen: majorLen, minorLen: minorLen,
                titleFontSize: titleFontSize, figure: figure, layerID: layer.id,
                drawLabels: layer.top.labelsVisible, into: &items)
        } else if layer.frameStyle == .boxed {
            appendHorizontalAxis(
                axis: layer.bottom, ticks: layout.bottomTicks, map: layout.bottomMap,
                position: .top, y: plot.maxY, plot: plot,
                majorLen: majorLen, minorLen: minorLen,
                titleFontSize: titleFontSize, figure: figure, layerID: layer.id,
                drawLabels: false, into: &items)
        }

        // 5. Right axis (explicitly visible, or mirrored when frameStyle == .boxed).
        if layer.right.visible {
            appendVerticalAxis(
                axis: layer.right, ticks: layout.rightTicks, map: layout.rightMap,
                position: .right, x: plot.maxX, plot: plot,
                majorLen: majorLen, minorLen: minorLen,
                titleFontSize: titleFontSize, figure: figure, layerID: layer.id,
                drawLabels: layer.right.labelsVisible, into: &items)
        } else if layer.frameStyle == .boxed {
            appendVerticalAxis(
                axis: layer.left, ticks: layout.leftTicks, map: layout.leftMap,
                position: .right, x: plot.maxX, plot: plot,
                majorLen: majorLen, minorLen: minorLen,
                titleFontSize: titleFontSize, figure: figure, layerID: layer.id,
                drawLabels: false, into: &items)
        }
    }

    private static func appendGrid(
        axis: Axis, ticks: ResolvedAxisTicks, map: ScaleMap,
        position: AxisPosition, layerID: UUID, plot: CGRect, into items: inout [SceneItem]
    ) {
        func emit(_ values: [Double], style: LineStyle) {
            guard style.visible, !values.isEmpty else { return }
            var path = ScenePath()
            for v in values {
                guard let coord = map.toPlot(v) else { continue }
                if position == .bottom || position == .top {
                    path.move(to: CGPoint(x: coord, y: plot.minY))
                    path.line(to: CGPoint(x: coord, y: plot.maxY))
                } else {
                    path.move(to: CGPoint(x: plot.minX, y: coord))
                    path.line(to: CGPoint(x: plot.maxX, y: coord))
                }
            }
            if !path.isEmpty {
                items.append(
                    SceneItem(
                        element: .grid(layer: layerID, position: position),
                        shape: .path(path),
                        stroke: StrokeStyle(color: style.color, width: style.width, dash: style.dash),
                        clip: plot))
            }
        }
        if let minor = axis.minorGrid { emit(ticks.minor, style: minor) }
        if let major = axis.majorGrid { emit(ticks.major, style: major) }
    }

    private static func appendHorizontalAxis(
        axis: Axis, ticks: ResolvedAxisTicks, map: ScaleMap,
        position: AxisPosition, y: CGFloat, plot: CGRect,
        majorLen: CGFloat, minorLen: CGFloat,
        titleFontSize: Double, figure: Figure, layerID: UUID,
        drawLabels: Bool, into items: inout [SceneItem]
    ) {
        let sign: CGFloat = position == .bottom ? -1 : 1
        let stroke = StrokeStyle(
            color: axis.color, width: axis.lineWidth, lineJoin: .miter, lineCap: .square)
        let vAlign: TextAlignment.Vertical = position == .bottom ? .top : .bottom
        let alignment = TextAlignment(horizontal: .center, vertical: vAlign)
        let angle = axis.labelRotation * .pi / 180
        let labels = axis.labelsVisible
            ? ticks.labelsThatFit(map: map, horizontal: true, alignment: alignment, angle: angle)
            : []
        let thinLogTicks = shouldThinLogTicks(axis: axis, ticks: ticks, labelCount: labels.count)

        // Spine + ticks in one crisp path.
        var path = ScenePath()
        path.move(to: CGPoint(x: plot.minX, y: y))
        path.line(to: CGPoint(x: plot.maxX, y: y))

        let (outMajor, inMajor) = tickExtents(direction: axis.tickDirection, length: majorLen)
        let (outMinor, inMinor) = tickExtents(direction: axis.tickDirection, length: minorLen)

        let majorPoints = thinLogTicks ? labels.map(\.coordinate) : ticks.major.compactMap(map.toPlot)
        for x in majorPoints {
            if outMajor > 0 || inMajor > 0 {
                path.move(to: CGPoint(x: x, y: y - sign * inMajor))
                path.line(to: CGPoint(x: x, y: y + sign * outMajor))
            }
        }
        for v in thinLogTicks ? [] : ticks.minor {
            guard let x = map.toPlot(v) else { continue }
            if outMinor > 0 || inMinor > 0 {
                path.move(to: CGPoint(x: x, y: y - sign * inMinor))
                path.line(to: CGPoint(x: x, y: y + sign * outMinor))
            }
        }
        items.append(
            SceneItem(
                element: .axis(layer: layerID, position: position),
                shape: .path(path),
                stroke: stroke))

        // Tick labels.
        var maxLabelHeight: CGFloat = 0
        if drawLabels {
            let labelY = y + sign * (outMajor + FigureLayout.tickToLabelGap)
            for (x, block) in labels {
                maxLabelHeight = max(maxLabelHeight, CGFloat(TextMeasurer.measure(block).height))
                items.append(
                    SceneItem(
                        element: .tickLabels(layer: layerID, position: position),
                        shape: .text(
                            block,
                            anchor: CGPoint(x: x, y: labelY),
                            alignment: alignment, angle: angle)))
            }
        }

        // Axis title.
        let fullTitle = FigureLayout.combinedTitle(axis.title, suffix: ticks.titleSuffix)
        if drawLabels, !fullTitle.isEmpty {
            let block = LabelMarkup.parse(
                fullTitle, font: axis.titleFont, fontSize: titleFontSize, fontFamily: figure.fontFamily, color: axis.color)
            let offset = outMajor
                + (maxLabelHeight > 0 ? FigureLayout.tickToLabelGap + maxLabelHeight : 0)
                + FigureLayout.labelToTitleGap
            let titleY = y + sign * offset
            let vAlign: TextAlignment.Vertical = position == .bottom ? .top : .bottom
            items.append(
                SceneItem(
                    element: .axisTitle(layer: layerID, position: position),
                    shape: .text(
                        block,
                        anchor: CGPoint(x: plot.midX, y: titleY),
                        alignment: TextAlignment(horizontal: .center, vertical: vAlign),
                        angle: 0)))
        }
    }

    private static func appendVerticalAxis(
        axis: Axis, ticks: ResolvedAxisTicks, map: ScaleMap,
        position: AxisPosition, x: CGFloat, plot: CGRect,
        majorLen: CGFloat, minorLen: CGFloat,
        titleFontSize: Double, figure: Figure, layerID: UUID,
        drawLabels: Bool, into items: inout [SceneItem]
    ) {
        let sign: CGFloat = position == .left ? -1 : 1
        let stroke = StrokeStyle(
            color: axis.color, width: axis.lineWidth, lineJoin: .miter, lineCap: .square)
        let hAlign: TextAlignment.Horizontal = position == .left ? .trailing : .leading
        let alignment = TextAlignment(horizontal: hAlign, vertical: .middle)
        let angle = axis.labelRotation * .pi / 180
        let labels = axis.labelsVisible
            ? ticks.labelsThatFit(map: map, horizontal: false, alignment: alignment, angle: angle)
            : []
        let thinLogTicks = shouldThinLogTicks(axis: axis, ticks: ticks, labelCount: labels.count)

        var path = ScenePath()
        path.move(to: CGPoint(x: x, y: plot.minY))
        path.line(to: CGPoint(x: x, y: plot.maxY))

        let (outMajor, inMajor) = tickExtents(direction: axis.tickDirection, length: majorLen)
        let (outMinor, inMinor) = tickExtents(direction: axis.tickDirection, length: minorLen)

        let majorPoints = thinLogTicks ? labels.map(\.coordinate) : ticks.major.compactMap(map.toPlot)
        for y in majorPoints {
            if outMajor > 0 || inMajor > 0 {
                path.move(to: CGPoint(x: x - sign * inMajor, y: y))
                path.line(to: CGPoint(x: x + sign * outMajor, y: y))
            }
        }
        for v in thinLogTicks ? [] : ticks.minor {
            guard let y = map.toPlot(v) else { continue }
            if outMinor > 0 || inMinor > 0 {
                path.move(to: CGPoint(x: x - sign * inMinor, y: y))
                path.line(to: CGPoint(x: x + sign * outMinor, y: y))
            }
        }
        items.append(
            SceneItem(
                element: .axis(layer: layerID, position: position),
                shape: .path(path),
                stroke: stroke))

        var maxLabelWidth: CGFloat = 0
        if drawLabels {
            let labelX = x + sign * (outMajor + FigureLayout.tickToLabelGap)
            for (y, block) in labels {
                maxLabelWidth = max(maxLabelWidth, CGFloat(TextMeasurer.measure(block).width))
                items.append(
                    SceneItem(
                        element: .tickLabels(layer: layerID, position: position),
                        shape: .text(
                            block,
                            anchor: CGPoint(x: labelX, y: y),
                            alignment: alignment, angle: angle)))
            }
        }

        let fullTitle = FigureLayout.combinedTitle(axis.title, suffix: ticks.titleSuffix)
        if drawLabels, !fullTitle.isEmpty {
            let block = LabelMarkup.parse(
                fullTitle, font: axis.titleFont, fontSize: titleFontSize, fontFamily: figure.fontFamily, color: axis.color)
            let offset = outMajor
                + (maxLabelWidth > 0 ? FigureLayout.tickToLabelGap + maxLabelWidth : 0)
                + FigureLayout.labelToTitleGap
            let titleX = x + sign * offset
            let angle = position == .left ? Double.pi / 2 : -Double.pi / 2
            items.append(
                SceneItem(
                    element: .axisTitle(layer: layerID, position: position),
                    shape: .text(
                        block,
                        anchor: CGPoint(x: titleX, y: plot.midY),
                        alignment: TextAlignment(horizontal: .center, vertical: .bottom),
                        angle: angle)))
        }
    }

    private static func shouldThinLogTicks(axis: Axis, ticks: ResolvedAxisTicks, labelCount: Int) -> Bool {
        guard axis.scale == .log10, case .automatic = axis.labelFormat else { return false }
        return labelCount > 0 && labelCount < ticks.major.count
    }

    private static func tickExtents(
        direction: TickDirection, length: CGFloat
    ) -> (out: CGFloat, inside: CGFloat) {
        switch direction {
        case .out: return (length, 0)
        case .in: return (0, length)
        case .both: return (length, length)
        case .none: return (0, 0)
        }
    }
}

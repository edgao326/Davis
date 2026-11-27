import CoreGraphics
import DavisCore
import DavisNumerics
import Foundation

extension SceneBuilder {
    static func appendPlot3D(
        _ plot: Plot3D, figure: Figure, data: DataProvider, theme: FigureTheme,
        size: CGSize, into items: inout [SceneItem]
    ) {
        let resolved = Plot3DData.resolve(plot.source, data: data)
        let inset = theme.legendInset
        let legendWidth = plot.showsColorLegend ? figure.baseFontSize * 5.8 : 0
        let frame = CGRect(
            x: inset, y: inset, width: max(1, size.width - 2 * inset - legendWidth),
            height: max(1, size.height - 3 * figure.baseFontSize))
        let render = Plot3DRender(plot: plot, figure: figure, theme: theme, frame: frame)
        let title = figure.layers.first.flatMap { $0.title.isEmpty ? nil : $0.title } ?? figure.name
        items.append(render.text(
            title, at: CGPoint(x: frame.midX, y: size.height - figure.baseFontSize * 1.4), addedSize: 2))
        guard let first = resolved.points.lazy.compactMap({ $0 }).first else {
            items.append(render.text(
                String(localized: "The plot has no data. Check the source."),
                at: CGPoint(x: size.width / 2, y: size.height / 2)))
            return
        }
        var domains = (0..<3).map { PlotDomain3D(low: first[$0], high: first[$0]) }
        for case let point? in resolved.points {
            for axis in domains.indices {
                domains[axis].low = min(domains[axis].low, point[axis])
                domains[axis].high = max(domains[axis].high, point[axis])
            }
        }
        let zData = domains[2]
        if resolved.style == .bars {
            domains[2].low = min(0, zData.low)
            domains[2].high = max(0, zData.high)
        }
        let colors = PlotDomain3D(low: plot.colorMap.min ?? zData.low, high: plot.colorMap.max ?? zData.high)
        let points = resolved.points.map { $0.map {
            PlotPoint3D(domains[0].fraction($0.x) - 0.5, domains[1].fraction($0.y) - 0.5,
                        (domains[2].fraction($0.z) - 0.5) * render.height)
        } }
        let titles = zip([plot.xTitle, plot.yTitle, plot.zTitle], resolved.titles).map { $0 ?? $1 }
        if plot.showsAxes { items += render.box() }
        items += render.geometry(resolved, normalized: points, color: colors, z: domains[2])
        if plot.showsAxes { items += render.axes(domains: domains, titles: titles) }
        if plot.showsColorLegend { items += render.legend(domain: colors, title: titles[2]) }
    }
}

private struct Plot3DRender {
    let plot: Plot3D
    let figure: Figure
    let theme: FigureTheme
    let frame: CGRect
    let projection: Projection3D
    let height = 0.75
    private var element: ElementRef { .layer(figure.layers.first?.id ?? figure.id) }
    private var ink: RGBA { theme.ink }

    init(plot: Plot3D, figure: Figure, theme: FigureTheme, frame: CGRect) {
        self.plot = plot
        self.figure = figure
        self.theme = theme
        self.frame = frame
        projection = Projection3D(plot.camera)
    }

    func screen(_ point: PlotPoint3D) -> CGPoint {
        let projected = projection.project(point)
        let scale = min(frame.width, frame.height) * 0.62
        return CGPoint(x: frame.midX + projected.x * scale, y: frame.midY + projected.y * scale)
    }

    func text(
        _ value: String, at point: CGPoint, addedSize: Double = 0, alignment: TextAlignment.Horizontal = .center
    ) -> SceneItem {
        label(LabelMarkup.parse(
            value, fontSize: figure.baseFontSize + addedSize, fontFamily: figure.fontFamily, color: ink),
            at: point, alignment: alignment)
    }

    private func label(_ block: TextBlock, at point: CGPoint, alignment: TextAlignment.Horizontal) -> SceneItem {
        SceneItem(
            element: element,
            shape: .text(block, anchor: point, alignment: .init(horizontal: alignment, vertical: .middle), angle: 0))
    }

    func geometry(
        _ data: Plot3DData, normalized points: [PlotPoint3D?], color: PlotDomain3D, z: PlotDomain3D
    ) -> [SceneItem] {
        var shapes: [(depth: Double, item: SceneItem)] = []
        let palette = ColorMaps.stops(named: plot.colorMap.name)
        func add(_ vertices: [PlotPoint3D], indices: [Int], shade: Double = 1) {
            let tint = tintAt(indices.compactMap { data.points[$0]?.z }, domain: color, palette: palette)
            let tintShaded = RGBA(tint.red * shade, tint.green * shade, tint.blue * shade)
            let projected = vertices.map(screen)
            guard let first = projected.first else { return }
            var path = ScenePath()
            if projected.count == 1 {
                let size = theme.symbolSize
                path.addEllipse(in: CGRect(x: first.x - size / 2, y: first.y - size / 2, width: size, height: size))
            } else {
                path.move(to: first)
                for point in projected.dropFirst() { path.line(to: point) }
                if projected.count > 2 { path.close() }
            }
            let outline = projected.count == 2
                ? StrokeStyle(color: tint, width: theme.lineWidth)
                : StrokeStyle(color: RGBA(ink.red, ink.green, ink.blue, theme.areaOpacity), width: theme.axisLineWidth / 2)
            let depth = vertices.map { projection.project($0).depth }.reduce(0, +) / Double(vertices.count)
            shapes.append((depth, SceneItem(
                element: element, shape: .path(path), stroke: outline,
                fill: projected.count == 2 ? nil : tintShaded, clip: frame)))
        }
        if let columns = data.columns, columns > 1, points.count > columns {
            let rows = points.count / columns
            for row in 0..<(rows - 1) {
                for col in 0..<(columns - 1) {
                    let start = row * columns + col
                    let quad = [start, start + 1, start + columns + 1, start + columns]
                    let vertices = quad.compactMap { points[$0] }
                    if vertices.count >= 3 { add(vertices, indices: quad) }
                }
            }
        }
        if shapes.isEmpty || data.style != nil {
            for (index, point) in points.enumerated() {
                guard let point else { continue }
                switch data.style {
                case .line:
                    if index > 0, let previous = points[index - 1] {
                        add([previous, point], indices: [index - 1, index])
                    }
                    let previousMissing = index == 0 || points[index - 1] == nil
                    let nextMissing = index + 1 == points.count || points[index + 1] == nil
                    if previousMissing && nextMissing { add([point], indices: [index]) }
                case .bars:
                    let radius = 0.018
                    let base = (z.fraction(0) - 0.5) * height
                    let corners = [(-radius, -radius), (radius, -radius), (radius, radius), (-radius, radius)]
                    let bottom = corners.map { PlotPoint3D(point.x + $0.0, point.y + $0.1, base) }
                    let top = corners.map { PlotPoint3D(point.x + $0.0, point.y + $0.1, point.z) }
                    add(top, indices: [index])
                    add(bottom, indices: [index], shade: 0.8)
                    for i in corners.indices {
                        let j = (i + 1) % corners.count
                        add([bottom[i], bottom[j], top[j], top[i]], indices: [index], shade: i.isMultiple(of: 2) ? 0.72 : 0.88)
                    }
                case .scatter, nil:
                    add([point], indices: [index])
                }
            }
        }
        return shapes.sorted { $0.depth < $1.depth }.map(\.item)
    }

    private func tintAt(_ values: [Double], domain: PlotDomain3D, palette: [RGBA]) -> RGBA {
        let fraction = values.map { min(1, max(0, domain.fraction($0))) }.reduce(0, +) / Double(max(1, values.count))
        let index = fraction * Double(palette.count - 1)
        let low = Int(index)
        let a = palette[low]
        let b = palette[min(low + 1, palette.count - 1)]
        let t = index - Double(low)
        return RGBA(a.red + (b.red - a.red) * t, a.green + (b.green - a.green) * t, a.blue + (b.blue - a.blue) * t)
    }

    private var floorCorners: [PlotPoint3D] {
        [PlotPoint3D(-0.5, -0.5, -height / 2), PlotPoint3D(0.5, -0.5, -height / 2),
         PlotPoint3D(0.5, 0.5, -height / 2), PlotPoint3D(-0.5, 0.5, -height / 2)]
    }

    func box() -> [SceneItem] {
        let gridInk = RGBA(ink.red, ink.green, ink.blue, theme.areaOpacity)
        var items: [SceneItem] = []
        for i in floorCorners.indices {
            let floor = floorCorners[i]
            let next = floorCorners[(i + 1) % 4]
            let top = PlotPoint3D(floor.x, floor.y, height / 2)
            items.append(line(screen(floor), screen(next), color: gridInk))
            items.append(line(screen(floor), screen(top), color: gridInk))
            items.append(line(screen(top), screen(PlotPoint3D(next.x, next.y, height / 2)), color: gridInk))
        }
        return items
    }

    func axes(domains: [PlotDomain3D], titles: [String]) -> [SceneItem] {
        guard let origin = floorCorners.max(by: { projection.project($0).depth < projection.project($1).depth })
        else { return [] }
        var items: [SceneItem] = []
        var captions: [SceneItem] = []
        var labels: [SceneItem] = []
        for axis in domains.indices {
            let domain = domains[axis]
            let length = axis == 2 ? height : 1
            let base = axis == 2 ? floorCorners.min(by: { screen($0).x < screen($1).x }) ?? origin : origin
            var edge = base
            edge[axis] = -base[axis]
            let start = screen(base), end = screen(edge)
            items.append(line(start, end, color: ink))
            let dx = end.x - start.x, dy = end.y - start.y
            let norm = max(1, hypot(dx, dy))
            let side = -dy * ((start.x + end.x) / 2 - frame.midX) + dx * ((start.y + end.y) / 2 - frame.midY)
            let direction = side < 0 ? -1.0 : 1.0
            let offset = CGPoint(x: -dy * direction / norm, y: dx * direction / norm)
            for value in ticks(in: domain) {
                var target = base
                target[axis] = (domain.fraction(value) - 0.5) * length
                let tick = screen(target)
                items.append(line(tick, displaced(tick, by: offset, distance: theme.majorTickLength), color: ink))
                let point = displaced(tick, by: offset, distance: theme.majorTickLength * 2)
                let alignment: TextAlignment.Horizontal = axis == 2 ? (offset.x < 0 ? .trailing : .leading) : .center
                labels.append(text(number(value), at: point, alignment: alignment))
            }
            let midpoint = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
            let anchor = axis == 2
                ? CGPoint(x: end.x + offset.x * figure.baseFontSize * 1.4, y: end.y + figure.baseFontSize * 1.25)
                : displaced(midpoint, by: offset, distance: figure.baseFontSize * 2.6)
            captions.append(text(titles[axis], at: anchor, addedSize: 1))
        }
        var occupied: [CGRect] = []
        for item in captions + labels {
            guard case .text(let block, let anchor, let alignment, _) = item.shape else { continue }
            let metrics = TextMeasurer.measure(block)
            let leading: Double
            switch alignment.horizontal {
            case .leading: leading = anchor.x
            case .center: leading = anchor.x - metrics.width / 2
            case .trailing: leading = anchor.x - metrics.width
            }
            let rect = CGRect(x: leading, y: anchor.y - metrics.height / 2, width: metrics.width, height: metrics.height)
                .insetBy(dx: -theme.axisLineWidth, dy: -theme.axisLineWidth)
            if frame.contains(rect), !occupied.contains(where: { $0.intersects(rect) }) {
                items.append(item)
                occupied.append(rect)
            }
        }
        return items
    }

    private func ticks(in domain: PlotDomain3D) -> [Double] {
        guard domain.low < domain.high else { return [domain.low] }
        let span = domain.high - domain.low
        let magnitude = max(abs(domain.low), abs(domain.high))
        if span.isFinite, span >= 1e-200, magnitude <= 1e200, magnitude / span < 1e14 {
            let major = Ticks.linear(min: domain.low, max: domain.high, target: 4).major
                .filter { $0 >= domain.low && $0 <= domain.high }
            if !major.isEmpty { return major }
        }
        return [0.0, 0.25, 0.5, 0.75, 1.0].map { domain.value(at: $0) }
    }

    func legend(domain: PlotDomain3D, title: String) -> [SceneItem] {
        let x = frame.maxX + theme.legendInset + theme.majorTickLength
        let height = frame.height * 0.46
        let bottom = frame.midY - height / 2
        let width = figure.baseFontSize
        let palette = ColorMaps.stops(named: plot.colorMap.name)
        let strip = height / 64
        var items: [SceneItem] = []
        for i in 0..<64 {
            let stripHeight = i == 63 ? strip : strip + theme.axisLineWidth
            let rect = CGRect(x: x, y: bottom + Double(i) * strip, width: width, height: stripHeight)
            let fill = tintAt([Double(i) / 63], domain: .init(low: 0, high: 1), palette: palette)
            items.append(SceneItem(element: element, shape: .path(.rect(rect)), fill: fill))
        }
        for fraction in domain.low == domain.high ? [0.5] : [0.0, 0.5, 1.0] {
            items.append(text(number(domain.value(at: fraction)),
                              at: CGPoint(x: x + figure.baseFontSize * 3.1, y: bottom + fraction * height)))
        }
        items.append(text(title, at: CGPoint(x: x + width / 2, y: bottom + height + theme.legendInset + theme.majorTickLength)))
        return items
    }

    private func line(_ a: CGPoint, _ b: CGPoint, color: RGBA) -> SceneItem {
        SceneItem(element: element, shape: .path(.line(from: a, to: b)),
                  stroke: StrokeStyle(color: color, width: theme.axisLineWidth), clip: frame)
    }

    private func displaced(_ p: CGPoint, by direction: CGPoint, distance: Double) -> CGPoint {
        CGPoint(x: p.x + distance * direction.x, y: p.y + distance * direction.y)
    }

    private func number(_ value: Double) -> String {
        String(format: "%.3g", value == 0 ? 0 : value).replacingOccurrences(of: "-", with: "−")
    }
}

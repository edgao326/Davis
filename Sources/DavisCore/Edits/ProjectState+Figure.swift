import Foundation

extension ProjectState {
    private func figureOrThrow(_ id: UUID) throws -> Figure {
        guard let f = figures[id] else { throw EditError("That figure does not exist.") }
        return f
    }

    private func layerIndex(_ f: Figure, _ id: UUID) throws -> Int {
        guard let i = f.layers.firstIndex(where: { $0.id == id }) else {
            throw EditError("That layer does not exist.")
        }
        return i
    }

    @discardableResult
    public mutating func addLayer(figure id: UUID) throws -> UUID {
        var f = try figureOrThrow(id)
        var layer = Layer(id: UUID(), theme: f.themeName.map { FigureTheme.named($0) })
        if let index = f.layers.indices.max(by: {
            let first = f.layers[$0].frame
            let second = f.layers[$1].frame
            return first.width * first.height < second.width * second.height
        }) {
            var frame = f.layers[index].frame
            if frame.width >= frame.height {
                let gap = frame.width * 0.04
                frame.width = (frame.width - gap) / 2
                layer.frame = frame
                layer.frame.x += frame.width + gap
                f.layers[index].frame = frame
            } else {
                let gap = frame.height * 0.04
                frame.height = (frame.height - gap) / 2
                layer.frame = frame
                frame.y += frame.height + gap
                f.layers[index].frame = frame
            }
        }
        f.layers.append(layer)
        f.revision += 1
        figures[id] = f
        return layer.id
    }

    public mutating func removeLayer(figure id: UUID, layer layerID: UUID) throws {
        var f = try figureOrThrow(id)
        let i = try layerIndex(f, layerID)
        guard f.layers.count > 1 else {
            throw EditError("A figure needs at least one layer.")
        }
        f.layers.remove(at: i)
        f.revision += 1
        figures[id] = f
    }

    public mutating func arrangeLayers(
        figure id: UUID, rows: Int, columns: Int,
        gap: Double = 0.02
    ) throws {
        var f = try figureOrThrow(id)
        let (capacity, overflow) = rows.multipliedReportingOverflow(by: columns)
        guard rows > 0, columns > 0, !overflow, capacity >= f.layers.count else {
            throw EditError("That grid cannot hold the layers.")
        }
        let w = (1 - Double(columns - 1) * gap) / Double(columns)
        let h = (1 - Double(rows - 1) * gap) / Double(rows)
        for i in f.layers.indices {
            let r = i / columns
            let c = i % columns
            f.layers[i].frame = UnitRect(
                x: Double(c) * (w + gap),
                y: Double(r) * (h + gap),
                width: w, height: h)
        }
        f.revision += 1
        figures[id] = f
    }

    @discardableResult
    public mutating func addSeries(
        figure id: UUID, layer layerID: UUID,
        series: Series
    ) throws -> UUID {
        var f = try figureOrThrow(id)
        let i = try layerIndex(f, layerID)
        f.layers[i].series.append(series)
        f.revision += 1
        figures[id] = f
        return series.id
    }

    public mutating func removeSeries(figure id: UUID, series seriesID: UUID) throws {
        var f = try figureOrThrow(id)
        for i in f.layers.indices {
            if let j = f.layers[i].series.firstIndex(where: { $0.id == seriesID }) {
                f.layers[i].series.remove(at: j)
                f.revision += 1
                figures[id] = f
                return
            }
        }
        throw EditError("That series does not exist.")
    }

    public mutating func updateSeries(
        figure id: UUID, series seriesID: UUID,
        _ update: (inout Series) -> Void
    ) throws {
        var f = try figureOrThrow(id)
        for i in f.layers.indices {
            if let j = f.layers[i].series.firstIndex(where: { $0.id == seriesID }) {
                update(&f.layers[i].series[j])
                f.revision += 1
                figures[id] = f
                return
            }
        }
        throw EditError("That series does not exist.")
    }

    public mutating func assignSeriesAxes(
        figure id: UUID, layer layerID: UUID, series seriesID: UUID,
        x: HorizontalAxis, y: VerticalAxis
    ) throws {
        var figure = try figureOrThrow(id)
        let index = try layerIndex(figure, layerID)
        var layer = figure.layers[index]
        guard let seriesIndex = layer.series.firstIndex(where: { $0.id == seriesID }) else {
            throw EditError("That series does not exist.")
        }
        layer.series[seriesIndex].xAxis = x
        layer.series[seriesIndex].yAxis = y
        if x == .top { layer.top.visible = true }
        if y == .right { layer.right.visible = true }
        figure.layers[index] = layer
        figure.revision += 1
        figures[id] = figure
    }

    public mutating func updateAxis(
        figure id: UUID, layer layerID: UUID,
        position: HorizontalAxis, _ update: (inout Axis) -> Void
    ) throws {
        var f = try figureOrThrow(id)
        let i = try layerIndex(f, layerID)
        switch position {
        case .bottom: update(&f.layers[i].bottom)
        case .top: update(&f.layers[i].top)
        }
        f.revision += 1
        figures[id] = f
    }

    public mutating func updateAxis(
        figure id: UUID, layer layerID: UUID,
        position: VerticalAxis, _ update: (inout Axis) -> Void
    ) throws {
        var f = try figureOrThrow(id)
        let i = try layerIndex(f, layerID)
        switch position {
        case .left: update(&f.layers[i].left)
        case .right: update(&f.layers[i].right)
        }
        f.revision += 1
        figures[id] = f
    }

    @discardableResult
    public mutating func addAnnotation(
        figure id: UUID, layer layerID: UUID,
        annotation: Annotation
    ) throws -> UUID {
        var f = try figureOrThrow(id)
        let i = try layerIndex(f, layerID)
        f.layers[i].annotations.append(annotation)
        f.revision += 1
        figures[id] = f
        return annotation.id
    }

    public mutating func removeAnnotation(figure id: UUID, annotation annotationID: UUID) throws {
        var f = try figureOrThrow(id)
        for i in f.layers.indices {
            if let j = f.layers[i].annotations.firstIndex(where: { $0.id == annotationID }) {
                f.layers[i].annotations.remove(at: j)
                f.revision += 1
                figures[id] = f
                return
            }
        }
        throw EditError("That annotation does not exist.")
    }

    /// Applies a theme to the whole figure: fonts, frame, axes, grid and every
    /// series' colours and symbols.
    public mutating func applyTheme(figure id: UUID, theme: FigureTheme) throws {
        var f = try figureOrThrow(id)
        f.themeName = theme.name
        f.fontFamily = theme.fontFamily
        f.baseFontSize = theme.baseFontSize
        f.background = theme.page
        for li in f.layers.indices {
            f.layers[li].titleFont = nil
            f.layers[li].legend.font = nil
            f.layers[li].legend.textColor = nil
            f.layers[li].legend.background = nil
            f.layers[li].applyAppearance(theme)
            for si in f.layers[li].series.indices {
                var series = f.layers[li].series[si]
                applyThemeSeries(theme, to: &series, index: si)
                f.layers[li].series[si] = series
            }
        }
        f.revision += 1
        figures[id] = f
    }

    private func applyThemeSeries(_ theme: FigureTheme, to series: inout Series, index: Int) {
        let roleColors: (series: RGBA, errorBars: RGBA?)?
        if theme == .modern,
            case .columns(let tableID, _, let y, let xError, let yError, _) = series.source,
            let role = tables[tableID]?.columns.first(where: { $0.id == y })?.role
        {
            roleColors = PlotFactory.roleColors(theme: theme, role: role, hasErrorBars: xError != nil || yError != nil)
        } else {
            roleColors = nil
        }
        let color = roleColors?.series ?? theme.color(at: index)
        series.style.line.color = color
        series.style.line.width = series.kind == .lineSymbol ? theme.lineSymbolLineWidth : theme.lineWidth
        series.style.symbol.shape = theme.symbol(at: index)
        series.style.symbol.size = series.kind == .lineSymbol ? theme.lineSymbolSize : theme.symbolSize
        series.style.symbol.fill = color
        if series.kind == .lineSymbol, theme == .modern {
            series.style.symbol.edge = theme.page
            series.style.symbol.edgeWidth = theme.axisLineWidth
        } else {
            series.style.symbol.edge = roleColors == nil ? color : SymbolStyle().edge
            series.style.symbol.edgeWidth = 0
        }
        series.style.fill.color = color
        switch series.kind {
        case .columns, .bars, .histogram: series.style.fill.opacity = 1
        default: series.style.fill.opacity = theme.areaOpacity
        }
        series.style.errorBars.width = theme.errorBarWidth
        series.style.errorBars.cap = theme.errorBarCap
        if let roleColors { series.style.errorBars.color = roleColors.errorBars }
        series.style.bars.gapPercent = theme.barGapPercent
        series.style.colorMap.name = theme.colorMap
    }

    public mutating func setFigureSize(figure id: UUID, preset: FigureSizePreset) throws {
        guard figures[id] != nil else { throw EditError("That figure does not exist.") }
        figures[id]?.width = preset.width
        figures[id]?.height = preset.height
        figures[id]?.baseFontSize = preset.baseFontSize
        figures[id]?.revision += 1
    }

    public mutating func setFigureSize(figure id: UUID, presetNamed name: String) throws {
        guard let preset = FigureSizePreset.named(name) else {
            throw EditError("Unknown figure size preset.")
        }
        try setFigureSize(figure: id, preset: preset)
    }
}

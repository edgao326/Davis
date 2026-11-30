import Foundation

/// Turns a column selection into series following the role rules: the X of a Y
/// column is the nearest X to its left, else the first X, else the row number;
/// error columns attach to the nearest Y to their left.
public enum PlotFactory {
    public static func figure(
        kind: SeriesKind, table: Table, columns: [UUID],
        theme: FigureTheme = .plain
    ) -> Figure {
        var figure = theme == .plain
            ? Figure(id: UUID(), name: table.name)
            : Figure(id: UUID(), name: table.name, theme: theme)
        figure.layers[0].title = table.label
        figure.layers[0].series = series(kind: kind, table: table, columns: columns, theme: theme)
        if theme == .modern, kind == .bars { figure.layers[0].applyAppearance(theme) }
        if let first = figure.layers[0].series.first {
            let titles = defaultAxisTitles(of: first, in: table)
            if let bottom = titles.bottom { figure.layers[0].bottom.title = bottom }
            if let left = titles.left { figure.layers[0].left.title = left }
        }
        return figure
    }

    /// The axis titles a new figure takes from its first series' columns.
    public static func defaultAxisTitles(
        of series: Series, in table: Table
    ) -> (bottom: String?, left: String?) {
        guard case .columns(_, let x, let y, _, _, _) = series.source else { return (nil, nil) }
        let yTitle = table.columns.first { $0.id == y }?.axisTitle ?? ""
        let xTitle = table.columns.first { $0.id == x }?.axisTitle ?? "Row number"
        switch series.kind {
        case .histogram: return (yTitle, nil)
        case .bars: return (yTitle, xTitle)
        case .pie, .box: return (nil, nil)
        default: return (xTitle, yTitle)
        }
    }

    public static func series(
        kind: SeriesKind, table: Table, columns: [UUID],
        theme: FigureTheme = .plain
    ) -> [Series] {
        if kind == .vectorsXYXY || kind == .vectorsXYAM {
            guard let vector = vectorColumns(table: table, columns: columns) else { return [] }
            var series = boundSeries(
                kind: kind, table: table, x: vector[0].id, y: vector[1], xError: nil, yError: nil,
                index: 0, theme: theme)
            series.source = .columns(
                table: table.id, x: vector[0].id, y: vector[1].id, xError: nil, yError: nil,
                extra: [vector[2].id, vector[3].id])
            return [series]
        }
        return columns.compactMap { id in
            guard let index = table.columns.firstIndex(where: { $0.id == id }),
                table.columns[index].role != .x,
                table.columns[index].role != .xError,
                table.columns[index].role != .yError
            else { return nil }
            let column = table.columns[index]
            let x = xColumn(for: index, in: table)
            let errors = errorColumns(for: index, in: table)
            var series = Series(
                id: UUID(), label: column.name, kind: kind,
                source: .columns(
                    table: table.id, x: x?.id, y: column.id,
                    xError: errors.x?.id, yError: errors.y?.id, extra: []))
            applyStyle(
                kind: kind, to: &series, index: columns.firstIndex(of: id) ?? 0,
                theme: theme, role: column.role, hasErrorBars: errors.x != nil || errors.y != nil)
            return series
        }
    }

    public static func vectorColumns(table: Table, columns: [UUID]) -> [Column]? {
        guard columns.count == 4, Set(columns).count == 4 else { return nil }
        let selected = columns.compactMap { id in
            table.columns.first { column in
                guard column.id == id, case .number = column.values else { return false }
                return true
            }
        }
        return selected.count == columns.count ? selected : nil
    }

    public static func boundSeries(
        kind: SeriesKind, table: Table, x: UUID?, y: Column, xError: UUID?, yError: UUID?,
        index: Int, theme: FigureTheme
    ) -> Series {
        var series = Series(
            id: UUID(), label: y.name, kind: kind,
            source: .columns(table: table.id, x: x, y: y.id, xError: xError, yError: yError, extra: []))
        series.explicitColumnBindings = true
        applyStyle(kind: kind, to: &series, index: index, theme: theme,
            role: y.role, hasErrorBars: xError != nil || yError != nil)
        return series
    }

    /// The sentence shown in the plot gallery footer, e.g.
    /// "Y: signal, noise · X: time" or "Y: signal · X: row number".
    public static func mappingDescription(table: Table, columns: [UUID]) -> String {
        var yNames: [String] = []
        var xNames: [String] = []
        for id in columns {
            guard let index = table.columns.firstIndex(where: { $0.id == id }) else { continue }
            let role = table.columns[index].role
            guard role != .x, role != .xError, role != .yError else { continue }
            yNames.append(table.columns[index].name)
            let xName = xColumn(for: index, in: table)?.name ?? "row number"
            if !xNames.contains(xName) { xNames.append(xName) }
        }
        return "Y: \(yNames.joined(separator: ", ")) · X: \(xNames.joined(separator: ", "))"
    }

    /// The nearest X column to the left of `yIndex`; else the first X column;
    /// else nil (the caller uses the row number).
    public static func xColumn(for yIndex: Int, in table: Table) -> Column? {
        if yIndex > 0 {
            for i in stride(from: yIndex - 1, through: 0, by: -1)
            where table.columns[i].role == .x {
                return table.columns[i]
            }
        }
        return table.columns.first { $0.role == .x }
    }

    /// Explicit axis links take precedence over unlinked, adjacent error columns.
    public static func errorColumns(for yIndex: Int, in table: Table) -> (x: Column?, y: Column?) {
        guard table.columns.indices.contains(yIndex) else { return (nil, nil) }
        func matches(_ column: Column, _ role: ColumnRole) -> Bool {
            if case .number = column.values { return column.role == role }
            return false
        }
        let xID = xColumn(for: yIndex, in: table)?.id
        let yID = table.columns[yIndex].id
        var x = xID.flatMap { id in
            table.columns.first { $0.errorTarget == id && matches($0, .xError) }
        }
        var y = table.columns.first { $0.errorTarget == yID && matches($0, .yError) }
        for i in (yIndex + 1)..<table.columns.count {
            let role = table.columns[i].role
            if role == .x || role == .y || role == .z { break }
            let candidate = table.columns[i]
            guard candidate.errorTarget == nil else { continue }
            if x == nil && matches(candidate, .xError) { x = candidate }
            if y == nil && matches(candidate, .yError) { y = candidate }
            if x != nil && y != nil { break }
        }
        return (x, y)
    }

    static func roleColors(
        theme: FigureTheme, role: ColumnRole, hasErrorBars: Bool
    ) -> (series: RGBA, errorBars: RGBA?)? {
        guard theme == .plain || theme == .modern else { return nil }
        return (
            ColumnRolePalette.plotColor(for: role),
            hasErrorBars ? ColumnRolePalette.plotColor(for: .yError) : nil
        )
    }

    public static func functionSeries(
        _ source: FunctionSource, label: String, index: Int, theme: FigureTheme
    ) -> Series {
        var series = Series(id: UUID(), label: label, kind: .line, source: .function(source))
        applyStyle(kind: .line, to: &series, index: index, theme: theme, role: .none, hasErrorBars: false)
        return series
    }

    private static func applyStyle(
        kind: SeriesKind, to series: inout Series, index: Int,
        theme: FigureTheme, role: ColumnRole, hasErrorBars: Bool
    ) {
        let roleColors = Self.roleColors(theme: theme, role: role, hasErrorBars: hasErrorBars)
        let color = roleColors?.series ?? theme.color(at: index)
        series.style.line = LineStyle(visible: true, color: color, width: theme.lineWidth)
        series.style.symbol.visible = true
        series.style.symbol.shape = theme.symbol(at: index)
        series.style.symbol.size = theme.symbolSize
        series.style.symbol.fill = color
        series.style.symbol.edgeWidth = 0
        series.style.fill = FillStyle(visible: false, color: color, opacity: theme.areaOpacity)
        series.style.errorBars.width = theme.errorBarWidth
        series.style.errorBars.cap = theme.errorBarCap
        series.style.errorBars.color = roleColors?.errorBars
        series.style.bars.gapPercent = theme.barGapPercent
        series.style.colorMap.name = theme.colorMap

        switch kind {
        case .scatter:
            series.style.line.visible = false
        case .line, .spline, .stepsVertical, .stepsHorizontal, .dropLines:
            series.style.symbol.visible = false
        case .lineSymbol:
            series.style.line.width = theme.lineSymbolLineWidth
            series.style.symbol.size = theme.lineSymbolSize
            if theme == .modern {
                series.style.symbol.edge = theme.page
                series.style.symbol.edgeWidth = theme.axisLineWidth
            }
        case .area:
            series.style.symbol.visible = false
            series.style.fill.visible = true
        case .columns, .bars, .histogram:
            series.style.line.visible = false
            series.style.symbol.visible = false
            series.style.fill.visible = true
            series.style.fill.opacity = 1
        default:
            break
        }
        if !hasErrorBars {
            series.style.errorBars.plus = false
            series.style.errorBars.minus = false
        }
    }
}

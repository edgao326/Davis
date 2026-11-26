import Foundation

public enum PlotFactory {
    public static func figure(kind: SeriesKind, table: Table, columns: [UUID], theme: FigureTheme = .standard) -> Figure {
        var figure = Figure(id: UUID(), name: table.name)
        figure.layers[0].series = series(kind: kind, table: table, columns: columns, theme: theme)
        return figure
    }
    public static func series(kind: SeriesKind, table: Table, columns: [UUID], theme: FigureTheme = .standard) -> [Series] {
        columns.compactMap { id in
            guard let index = table.columns.firstIndex(where: { $0.id == id }) else { return nil }
            let column = table.columns[index]
            let x = xColumn(for: index, in: table)
            let errors = errorColumns(for: index, in: table)
            var series = Series(id: UUID(), label: column.name, kind: kind, source: .columns(table: table.id, x: x?.id, y: column.id, xError: errors.x?.id, yError: errors.y?.id, extra: []))
            let color = theme.colors[(seriesIndex(in: columns, id: id))%max(theme.colors.count,1)]
            series.style.line.color=color;series.style.symbol.fill=color;series.style.symbol.edge=color
            series.style.symbol.shape=theme.symbols[(seriesIndex(in: columns,id:id))%max(theme.symbols.count,1)]
            return series
        }
    }
    private static func seriesIndex(in columns:[UUID],id:UUID)->Int{columns.firstIndex(of:id) ?? 0}
    public static func xColumn(for yIndex: Int, in table: Table) -> Column? {
        if yIndex>0{for i in stride(from:yIndex-1,through:0,by:-1) where table.columns[i].role == .x{return table.columns[i]}}
        return table.columns.first { $0.role == .x }
    }
    public static func errorColumns(for yIndex: Int, in table: Table) -> (x: Column?, y: Column?) {
        var x:Column?,y:Column?
        if yIndex>0{for i in stride(from:yIndex-1,through:0,by:-1){if table.columns[i].role == .xError && x == nil{x=table.columns[i]};if table.columns[i].role == .yError && y == nil{y=table.columns[i]};if x != nil && y != nil{break};if table.columns[i].role == .y && i != yIndex{break}}}
        return (x,y)
    }
}

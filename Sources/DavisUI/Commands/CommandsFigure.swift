import DavisCore
import DavisPlot
import SwiftUI

extension GridSelection {
    var selectedColumnIndices: [Int] {
        switch self {
        case .columns(let set, _): return set.sorted()
        case .cells(let anchor, let active):
            let lo = min(anchor.column, active.column)
            let hi = max(anchor.column, active.column)
            return Array(lo...hi)
        case .rows, .all: return []
        }
    }
}

extension CommandDefinitions {
    static func plotAndFigureCommands(into registry: CommandRegistry) {
        plot3DCommands(into: registry)
        registry.register(AppCommand(
            id: "plot.function", title: "Function…", menuPath: ["Plot"],
            isEnabled: { _ in .enabled },
            run: { $0.workspace.functionCurvePresented = true }))
        let plotKinds: [(String, String, SeriesKind)] = [
            ("plot.line", "Line", .line),
            ("plot.scatter", "Scatter", .scatter),
            ("plot.lineSymbol", "Line + Symbol", .lineSymbol),
            ("plot.spline", "Spline", .spline),
            ("plot.stepsVertical", "Vertical Steps", .stepsVertical),
            ("plot.stepsHorizontal", "Horizontal Steps", .stepsHorizontal),
            ("plot.columns", "Columns", .columns),
            ("plot.bars", "Bars", .bars),
            ("plot.area", "Area", .area),
            ("plot.histogram", "Histogram", .histogram),
            ("plot.box", "Box", .box),
            ("plot.pie", "Pie", .pie),
            ("plot.vectorsXYXY", "Vectors XYXY", .vectorsXYXY),
            ("plot.vectorsXYAM", "Vectors XYAM", .vectorsXYAM),
        ]

        for (id, title, kind) in plotKinds {
            registry.register(
                AppCommand(
                    id: id, title: title, menuPath: ["Plot"],
                    isEnabled: { plotAvailability(kind, context: $0) },
                    run: { ctx in
                        createPlotFromActiveTable(kind: kind, context: ctx)
                    }))
        }

        registry.register(
            AppCommand(
                id: "plot.stackedHistogram", title: "Stacked Histogram", menuPath: ["Plot"],
                isEnabled: { ctx in
                    guard let id = activeTable(ctx), let table = ctx.state.tables[id] else { return needsTable }
                    let indices = ctx.workspace.tableSelection?.selectedColumnIndices ?? []
                    return histogramColumns(in: table, indices: indices).count >= 2
                        ? .enabled
                        : .disabled(String(localized: "Select at least two numeric data columns."))
                },
                run: { _ = openPlotFromActiveTable(kind: .histogram, context: $0, stackedHistograms: true) }))

        registry.register(
            AppCommand(
                id: "plot.gallery", title: "Plot Gallery…", menuPath: ["Plot"],
                isEnabled: { ctx in
                    if case .table = ctx.activeItem { return .enabled }
                    return DiagnosticPlotDraft.availableFits(in: ctx.state, for: ctx.activeItem).isEmpty
                        ? .disabled(String(localized: "Select a table or a figure with a fit.")) : .enabled
                },
                run: { ctx in
                    ctx.workspace.plotGalleryPresented.toggle()
                }))

        registry.register(
            AppCommand(
                id: "figure.rescale", title: "Rescale to Show All",
                menuPath: ["Figure"],
                shortcut: KeyboardShortcut("r", modifiers: [.command, .shift]),
                shortcutText: "⇧⌘R",
                isEnabled: { ctx in
                    guard case .figure = ctx.activeItem else {
                        return needsFigure
                    }
                    return .enabled
                },
                run: { ctx in
                    ctx.workspace.figureActions?.rescaleAll()
                }))

        registry.register(
            AppCommand(
                id: "figure.addLayer", title: "Add Layer", menuPath: ["Figure"],
                isEnabled: { ctx in
                    guard case .figure(let id) = ctx.activeItem else {
                        return needsFigure
                    }
                    if ctx.state.figures[id]?.plot3D != nil { return needs2DFigure }
                    return .enabled
                },
                run: { ctx in
                    guard case .figure(let fid) = ctx.workspace.activeItem else { return }
                    _ = ctx.project.perform(String(localized: "Add Layer")) { state in
                        try state.addLayer(figure: fid)
                    }
                }))

        registry.register(
            AppCommand(
                id: "figure.addTimeStamp", title: "Add Time Stamp", menuPath: ["Figure"],
                isEnabled: { ctx in
                    guard case .figure(let id)? = ctx.activeItem, let figure = ctx.state.figures[id] else {
                        return needsFigure
                    }
                    return figure.plot3D == nil && !figure.layers.isEmpty ? .enabled : needs2DFigure
                },
                run: { addTimeStamp(context: $0) }))

        registry.register(
            AppCommand(
                id: "figure.arrange2x2", title: "Arrange Layers 2 × 2", menuPath: ["Figure"],
                isEnabled: { ctx in
                    guard case .figure(let id) = ctx.activeItem else {
                        return needsFigure
                    }
                    if ctx.state.figures[id]?.plot3D != nil { return needs2DFigure }
                    return .enabled
                },
                run: { ctx in
                    guard case .figure(let fid) = ctx.workspace.activeItem else { return }
                    _ = ctx.project.perform(String(localized: "Arrange Layers")) { state in
                        guard var f = state.figures[fid] else { return }
                        LayerArrange.apply(.grid2x2, to: &f)
                        state.figures[fid] = f
                    }
                }))
    }

    public static func createPlotFromActiveTable(kind: SeriesKind, context: CommandContext) {
        _ = openPlotFromActiveTable(kind: kind, context: context)
    }

    static func canPlotAndFitDecay(_ context: CommandContext) -> Bool {
        guard case .table(let id) = context.workspace.activeItem,
            let table = context.project.state.tables[id],
            let indices = context.workspace.tableSelection?.selectedColumnIndices,
            indices.count == 2, indices.allSatisfy(table.columns.indices.contains),
            let x = indices.first(where: { table.columns[$0].role == .x }),
            let y = indices.first(where: { table.columns[$0].role == .y }),
            case .number = table.columns[x].values,
            case .number = table.columns[y].values
        else { return false }
        return PlotFactory.xColumn(for: y, in: table)?.id == table.columns[x].id
    }

    static func plotAndFitDecay(_ context: CommandContext) {
        guard canPlotAndFitDecay(context),
            let id = openPlotFromActiveTable(kind: .scatter, context: context)
        else { return }
        context.workspace.figureSelection = .figure
        guard context.workspace.activeItem == .figure(id) else { return }
        runQuickFit(model: .expDecay(order: 1), context: context)
    }

    private static func plotAvailability(_ kind: SeriesKind, context: CommandContext) -> CommandAvailability {
        guard let id = activeTable(context), let table = context.state.tables[id] else { return needsTable }
        if kind == .vectorsXYXY || kind == .vectorsXYAM {
            let indices = context.workspace.tableSelection?.selectedColumnIndices ?? []
            if PlotFactory.vectorColumns(table: table, columns: selectedPlotColumns(in: table, indices: indices)) == nil {
                return .disabled(String(localized: "Select four numeric columns in vector field order."))
            }
        }
        return .enabled
    }

    static func selectedPlotColumns(in table: DavisCore.Table, indices: [Int]) -> [UUID] {
        indices.compactMap { table.columns.indices.contains($0) ? table.columns[$0].id : nil }
    }

    private static func histogramColumns(in table: DavisCore.Table, indices: [Int]) -> [UUID] {
        indices.compactMap { i in
            guard table.columns.indices.contains(i) else { return nil }
            let column = table.columns[i]
            guard case .number = column.values, column.role != .x,
                column.role != .xError, column.role != .yError else { return nil }
            return column.id
        }
    }

    static func addTimeStamp(context: CommandContext, date: Date = Date()) {
        guard case .figure(let fid)? = context.activeItem, let figure = context.state.figures[fid],
            figure.plot3D == nil else { return }
        let selected = CanvasSelection(element: context.workspace.figureSelection).layerID
        let layouts = FigureLayout.compute(figure, data: context.state)
        guard let layout = layouts.first(where: { $0.layerID == selected }) ?? layouts.first,
            figure.width > 0, figure.height > 0 else { return }
        let inset = FigureLayout.pagePadding
        let label = TextAnnotation(
            text: date.formatted(date: .abbreviated, time: .standard),
            x: (layout.plotRect.minX + inset) / figure.width,
            y: (layout.plotRect.maxY - inset - figure.baseFontSize) / figure.height,
            pageCoordinates: true)
        let added = context.project.perform(String(localized: "Add Time Stamp")) {
            try $0.addAnnotation(figure: fid, layer: layout.layerID, annotation: .text(label))
        }
        if case .success = added {
            context.workspace.figureSelection = .annotation(layer: layout.layerID, id: label.id)
        }
    }

    private static func openPlotFromActiveTable(
        kind: SeriesKind, context: CommandContext, stackedHistograms: Bool = false
    ) -> UUID? {
        guard case .table(let tid) = context.workspace.activeItem,
            let table = context.project.state.tables[tid]
        else { return nil }
        let indices = context.workspace.tableSelection?.selectedColumnIndices ?? []
        let isVector = kind == .vectorsXYXY || kind == .vectorsXYAM
        let colIDs: [UUID]
        if stackedHistograms {
            colIDs = histogramColumns(in: table, indices: indices)
            guard colIDs.count >= 2 else { return nil }
        } else if indices.isEmpty && !isVector {
            colIDs = table.columns.filter { $0.role == .y }.map(\.id)
        } else {
            colIDs = selectedPlotColumns(in: table, indices: indices)
        }
        guard !colIDs.isEmpty else { return nil }
        var fig = PlotFactory.figure(kind: kind, table: table, columns: colIDs, theme: .modern)
        guard !isVector || fig.layers.contains(where: { !$0.series.isEmpty }) else { return nil }
        if stackedHistograms { LayerArrange.stackHistograms(in: &fig, table: table) }
        let name = stackedHistograms ? "\(table.name) Stacked Histogram" : "\(table.name) \(kind.rawValue)"
        var createdFigureID: UUID?
        _ = context.project.perform(String(localized: "New Plot")) { state in
            let fid = try state.addFigure(name: name)
            if var created = state.figures[fid] {
                created.layers = fig.layers
                if stackedHistograms { created.height = fig.height }
                created.revision &+= 1
                state.figures[fid] = created
            }
            createdFigureID = fid
        }
        if let fid = createdFigureID {
            context.workspace.openInSplit(.figure(fid), state: context.project.state)
        }
        return createdFigureID
    }
}

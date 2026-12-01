import DavisCore
import SwiftUI

extension CommandDefinitions {
    static let needsSeriesOrY = CommandAvailability.disabled(
        String(localized: "Select a series or a Y column."))

    static func analysisCommands(into registry: CommandRegistry) {
        registry.register(
            AppCommand(
                id: "figure.addLinearFit", title: "Add Linear Fit", menuPath: ["Figure"],
                isEnabled: { ctx in figureAnalysisSource(ctx) == nil ? needsSeriesOrY : .enabled },
                run: { ctx in runQuickFit(model: .linear, context: ctx) }))

        let quickFits: [(String, String, FitModelSpec, KeyboardShortcut?, String?)] = [
            ("analysis.quickFit.linear", "Linear", .linear,
             KeyboardShortcut("l", modifiers: [.command, .shift]), "⇧⌘L"),
            ("analysis.quickFit.poly", "Polynomial…", .polynomial(order: 2), nil, nil),
            ("analysis.quickFit.expDecay", "Exponential Decay (1st Order)", .expDecay(order: 1), nil, nil),
            ("analysis.quickFit.expDecay2", "Exponential Decay (2nd Order)", .expDecay(order: 2), nil, nil),
            ("analysis.quickFit.expDecay3", "Exponential Decay (3rd Order)", .expDecay(order: 3), nil, nil),
            ("analysis.quickFit.expGrowth", "Exponential Growth", .expGrowth, nil, nil),
            ("analysis.quickFit.boltzmann", "Boltzmann (Sigmoidal)", .boltzmann, nil, nil),
            ("analysis.quickFit.gauss", "Gaussian", .gauss, nil, nil),
            ("analysis.quickFit.gaussAmp", "Gaussian (Amplitude)", .gaussAmp, nil, nil),
            ("analysis.quickFit.lorentz", "Lorentzian", .lorentz, nil, nil),
        ]

        for (id, title, model, shortcut, shortcutText) in quickFits {
            registry.register(
                AppCommand(
                    id: id, title: title, menuPath: ["Analysis", "Quick Fit"],
                    shortcut: shortcut, shortcutText: shortcutText, section: 0,
                    isEnabled: { ctx in resolveDataRange(ctx) == nil ? needsSeriesOrY : .enabled },
                    run: { ctx in runQuickFit(model: model, context: ctx) }))
        }

        registry.register(
            AppCommand(
                id: "analysis.fit.multipeak", title: "Multi-Peak Fit…",
                menuPath: ["Analysis"], section: 0,
                isEnabled: { ctx in setupRangeAvailability(ctx) },
                run: { ctx in openAnalysisDraft(model: .multiGauss(peaks: 2), context: ctx) }))

        registry.register(
            AppCommand(
                id: "analysis.fit.wizard", title: "Fit Wizard…",
                menuPath: ["Analysis"], section: 0,
                isEnabled: { ctx in setupRangeAvailability(ctx) },
                run: { ctx in openAnalysisDraft(model: .linear, context: ctx) }))

        registry.register(
            AppCommand(
                id: "analysis.fit.custom", title: "Custom Fit…",
                menuPath: ["Analysis"],
                shortcut: KeyboardShortcut("f", modifiers: [.command, .shift]),
                shortcutText: "⇧⌘F", section: 0,
                isEnabled: { ctx in setupRangeAvailability(ctx) },
                run: { ctx in
                    openAnalysisDraft(
                        model: .custom(expression: "y0 + A*exp(-x/t)", parameters: ["y0", "A", "t"]),
                        context: ctx)
                }))

        registry.register(
            AppCommand(
                id: "analysis.smooth", title: "Smooth…", menuPath: ["Analysis"], section: 1,
                isEnabled: { ctx in resolveDataRange(ctx) == nil ? needsSeriesOrY : .enabled },
                run: { ctx in
                    guard let range = resolveDataRange(ctx) else { return }
                    openDraft(
                        name: String(localized: "Smooth"),
                        spec: .smooth(SmoothSpec(input: range, method: .savitzkyGolay(left: 2, right: 2, order: 2))),
                        context: ctx)
                }))

        registry.register(
            AppCommand(
                id: "analysis.fftFilter", title: "FFT Filter…", menuPath: ["Analysis"], section: 1,
                isEnabled: { ctx in resolveDataRange(ctx) == nil ? needsSeriesOrY : .enabled },
                run: { ctx in
                    guard let range = resolveDataRange(ctx) else { return }
                    openDraft(
                        name: String(localized: "FFT filter"),
                        spec: .fftFilter(FFTFilterSpec(input: range, kind: .low, f1: 0.2)),
                        context: ctx)
                }))

        registry.register(
            AppCommand(
                id: "analysis.fft", title: "FFT…", menuPath: ["Analysis"], section: 1,
                isEnabled: { ctx in resolveDataRange(ctx) == nil ? needsSeriesOrY : .enabled },
                run: { ctx in
                    guard let range = resolveDataRange(ctx) else { return }
                    openDraft(
                        name: String(localized: "FFT"),
                        spec: .fft(FFTSpec(table: range.table, real: range.y, x: range.x)),
                        context: ctx)
                }))

        registry.register(
            AppCommand(
                id: "analysis.interpolate", title: "Interpolate…", menuPath: ["Analysis"], section: 1,
                isEnabled: { ctx in resolveDataRange(ctx) == nil ? needsSeriesOrY : .enabled },
                run: { ctx in
                    guard let range = resolveDataRange(ctx) else { return }
                    openDraft(
                        name: String(localized: "Interpolate"),
                        spec: .interpolate(InterpolateSpec(input: range, method: .cubic, from: 0, to: 10, points: 100)),
                        context: ctx)
                }))

        registry.register(
            AppCommand(
                id: "analysis.integrate", title: "Integrate…", menuPath: ["Analysis"], section: 1,
                isEnabled: { ctx in resolveDataRange(ctx) == nil ? needsSeriesOrY : .enabled },
                run: { ctx in
                    guard let range = resolveDataRange(ctx) else { return }
                    openDraft(
                        name: String(localized: "Integrate"),
                        spec: .integrate(IntegrateSpec(input: range, method: .linear)),
                        context: ctx)
                }))

        registry.register(
            AppCommand(
                id: "analysis.differentiate", title: "Differentiate", menuPath: ["Analysis"], section: 1,
                isEnabled: { ctx in resolveDataRange(ctx) == nil ? needsSeriesOrY : .enabled },
                run: { ctx in
                    guard let range = resolveDataRange(ctx) else { return }
                    openDraft(
                        name: String(localized: "Differentiate"),
                        spec: .differentiate(DifferentiateSpec(input: range)),
                        context: ctx)
                }))

        registry.register(
            AppCommand(
                id: "analysis.translate.vertical", title: "Vertical",
                menuPath: ["Analysis", "Translate"], section: 2,
                isEnabled: { ctx in
                    guard case .figure(let id) = ctx.activeItem else { return needsFigure }
                    if ctx.state.figures[id]?.plot3D != nil { return needs2DFigure }
                    return .enabled
                },
                run: { ctx in ctx.workspace.activeTool = .translateVertical }))

        registry.register(
            AppCommand(
                id: "analysis.translate.horizontal", title: "Horizontal",
                menuPath: ["Analysis", "Translate"], section: 2,
                isEnabled: { ctx in
                    guard case .figure(let id) = ctx.activeItem else { return needsFigure }
                    if ctx.state.figures[id]?.plot3D != nil { return needs2DFigure }
                    return .enabled
                },
                run: { ctx in ctx.workspace.activeTool = .translateHorizontal }))
    }

    struct FigureAnalysisSource {
        let figureID: UUID
        let layerID: UUID
        let series: Series
        let range: DataRange

        var origin: AnalysisFigureOrigin {
            AnalysisFigureOrigin(id: figureID, layer: layerID, series: series.id)
        }
    }

    static func figureAnalysisSource(_ ctx: CommandContext) -> FigureAnalysisSource? {
        guard case .figure(let fid) = ctx.activeItem, let figure = ctx.state.figures[fid],
            figure.plot3D == nil
        else { return nil }
        let selection = ctx.workspace.figureSelection
        let selected: (UUID, UUID)?
        switch selection {
        case .series(let layer, let id), .point(let layer, let id, _): selected = (layer, id)
        default: selected = nil
        }

        func source(in layer: Layer, from series: Series) -> FigureAnalysisSource? {
            guard case .columns(let tid, let xid, let yid, _, let yErr, _) = series.source,
                ctx.state.tables[tid] != nil
            else { return nil }
            let r = ctx.workspace.figureRanges[fid]
            let range = DataRange(
                table: tid, x: xid, y: yid, yError: yErr, rows: series.rows, xMin: r?.minX, xMax: r?.maxX)
            return FigureAnalysisSource(figureID: fid, layerID: layer.id, series: series, range: range)
        }
        if let (layerID, seriesID) = selected, let layer = figure.layers.first(where: { $0.id == layerID }),
            let series = layer.series.first(where: { $0.id == seriesID })
        {
            return source(in: layer, from: series)
        }
        for layer in figure.layers {
            for series in layer.series where series.visible {
                if let source = source(in: layer, from: series) { return source }
            }
        }
        return nil
    }

    /// Resolves the analysis input from the active figure or table.
    public static func resolveDataRange(_ ctx: CommandContext) -> DataRange? {
        switch ctx.workspace.activeItem {
        case .figure:
            return figureAnalysisSource(ctx)?.range
        case .table(let tid):
            guard let table = ctx.project.state.tables[tid] else { return nil }
            let sel = ctx.workspace.tableSelection?.selectedColumnIndices ?? []
            let yCol = sel.compactMap { table.columns.indices.contains($0) ? table.columns[$0] : nil }
                .first(where: { $0.role == .y })
                ?? table.columns.first(where: { $0.role == .y })
            guard let y = yCol else { return nil }
            guard let index = table.columns.firstIndex(where: { $0.id == y.id }) else { return nil }
            let xCol = PlotFactory.xColumn(for: index, in: table)
            let yErr = PlotFactory.errorColumns(for: index, in: table).y
            return DataRange(table: tid, x: xCol?.id, y: y.id, yError: yErr?.id)
        default:
            return nil
        }
    }

    public static func runQuickFit(model: FitModelSpec, context: CommandContext) {
        guard let range = resolveDataRange(context) else { return }
        let draft = makeFitDraft(model: model, range: range, source: figureAnalysisSource(context))
        let project = context.project
        context.workspace.requestAnalysisChange { workspace in
            draft.commit(into: project, workspace: workspace)
            workspace.presentAnalysis(draft)
        }
    }

    private static func openAnalysisDraft(model: FitModelSpec, context: CommandContext) {
        guard let range = resolveSetupDataRange(context) else { return }
        let draft = makeFitDraft(model: model, range: range, source: figureAnalysisSource(context))
        context.workspace.requestAnalysisChange { $0.presentAnalysis(draft) }
    }

    private static func makeFitDraft(
        model: FitModelSpec, range: DataRange, source: FigureAnalysisSource?
    ) -> AnalysisDraft {
        var fit = FitSpec(input: range, model: model)
        fit.curve = .uniform(points: 100)
        if range.yError != nil { fit.weighting = .yError }
        return AnalysisDraft(
            name: model.displayName, spec: .fit(fit), origin: source?.origin,
            xAxis: source?.series.xAxis ?? .bottom, yAxis: source?.series.yAxis ?? .left)
    }

    private static func openDraft(name: String, spec: DerivationSpec, context: CommandContext) {
        let source = figureAnalysisSource(context)
        let draft = AnalysisDraft(
            name: name, spec: spec, origin: source?.origin,
            xAxis: source?.series.xAxis ?? .bottom, yAxis: source?.series.yAxis ?? .left)
        context.workspace.requestAnalysisChange { $0.presentAnalysis(draft) }
    }
}

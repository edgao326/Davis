import DavisCore
import SwiftUI

extension CanvasToolKind {
    var commandID: String { "figure.tool.\(rawValue)" }
}

extension CommandDefinitions {
    static func figureToolCommands(into registry: CommandRegistry) {
        for tool in CanvasToolKind.toolbarTools {
            registry.register(AppCommand(
                id: tool.commandID, title: tool.title, menuPath: ["Figure", "Tools"],
                symbol: tool.symbol,
                isEnabled: { ctx in figureDataTarget(ctx) == nil ? needs2DFigure : .enabled },
                run: { $0.workspace.activeTool = tool }
            ))
        }
        registry.register(AppCommand(
            id: "figure.addSeries", title: String(localized: "Add Series…"),
            menuPath: ["Figure"], section: 1,
            isEnabled: { ctx in
                guard figureDataTarget(ctx) != nil else { return needs2DFigure }
                return ctx.state.tables.values.contains { !SeriesDataDraft.valueColumns($0).isEmpty }
                    ? .enabled : .disabled(String(localized: "Add a numeric column to a table first."))
            },
            run: { ctx in
                guard let figure = figureDataTarget(ctx) else { return }
                showSeriesData(.add(figure.id), workspace: ctx.workspace)
            }
        ))
        registry.register(AppCommand(
            id: "figure.addUncertainty", title: String(localized: "Add Uncertainty…"),
            menuPath: ["Figure"], section: 1,
            isEnabled: { ctx in
                guard let figure = figureDataTarget(ctx) else { return needs2DFigure }
                return selectedColumnSeries(in: figure, workspace: ctx.workspace) == nil
                    ? .disabled(String(localized: "Select a series linked to table columns.")) : .enabled
            },
            run: { ctx in
                guard let figure = figureDataTarget(ctx),
                    let (layer, series) = selectedColumnSeries(in: figure, workspace: ctx.workspace)
                else { return }
                showSeriesData(.edit(figure.id, layer, series), workspace: ctx.workspace)
            }
        ))
    }

    private static func figureDataTarget(_ context: CommandContext) -> Figure? {
        guard case .figure(let id) = context.activeItem,
            let figure = context.state.figures[id], figure.plot3D == nil
        else { return nil }
        return figure
    }

    private static func selectedColumnSeries(in figure: Figure, workspace: WorkspaceModel) -> (UUID, UUID)? {
        let layerID: UUID
        let seriesID: UUID
        switch workspace.figureSelection {
        case .series(let layer, let id), .point(let layer, let id, _):
            (layerID, seriesID) = (layer, id)
        default: return nil
        }
        guard let series = figure.layers.first(where: { $0.id == layerID })?
            .series.first(where: { $0.id == seriesID }),
            case .columns(let tid, _, _, _, _, _) = series.source,
            tid != figure.diagnosticSource?.tableID
        else { return nil }
        return (layerID, seriesID)
    }

    private static func showSeriesData(_ request: FigureSeriesDataRequest, workspace: WorkspaceModel) {
        workspace.figureSeriesDataRequest = request
        workspace.inspectorVisible = true
        workspace.inspectorTab = "Data"
    }
}

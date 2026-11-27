import DavisCore
import SwiftUI

extension CommandDefinitions {
    static var needs2DFigure: CommandAvailability { .disabled(String(localized: "Select a 2D figure.")) }

    static func plot3DCommands(into registry: CommandRegistry) {
        registry.register(AppCommand(
            id: "plot.surfaceMatrix", title: "Matrix Surface", menuPath: ["Plot", "3D"],
            isEnabled: { context in
                if case .matrix = context.activeItem { return .enabled }
                return .disabled(String(localized: "Open a matrix to plot its surface."))
            },
            run: { context in
                guard case .matrix(let id) = context.activeItem, let matrix = context.state.matrices[id] else { return }
                createPlot3D(.matrix(id), name: "\(matrix.name) Surface", context: context)
            }))
        registry.register(AppCommand(
            id: "plot.surfaceFunction", title: "Function Surface…", menuPath: ["Plot", "3D"],
            isEnabled: { _ in .enabled },
            run: { $0.workspace.surfaceFunctionPresented = true }))

        let titles: [(XYZPlotStyle, String)] = [
            (.scatter, String(localized: "XYZ Scatter")),
            (.line, String(localized: "XYZ Line")),
            (.bars, String(localized: "XYZ Bars")),
        ]
        for (style, title) in titles {
            registry.register(AppCommand(
                id: "plot.xyz.\(style.rawValue)", title: title, menuPath: ["Plot", "3D"],
                isEnabled: { context in
                    xyzColumns(context) == nil
                        ? .disabled(String(localized: "Select three numeric columns in X, Y, Z order, or assign X, Y, and Z roles."))
                        : .enabled
                },
                run: { context in
                    guard let (table, columns) = xyzColumns(context) else { return }
                    createPlot3D(
                        .columns(table: table.id, x: columns[0], y: columns[1], z: columns[2], style: style),
                        name: "\(table.name) \(title)", context: context)
                }))
        }
    }

    private static func xyzColumns(_ context: CommandContext) -> (DavisCore.Table, [UUID])? {
        guard case .table(let id) = context.activeItem, let table = context.state.tables[id] else { return nil }
        let indices = context.workspace.tableSelection?.selectedColumnIndices ?? []
        let selected = indices.compactMap { table.columns.indices.contains($0) ? table.columns[$0] : nil }
        func numeric(_ column: Column) -> Bool {
            if case .text = column.values { return false }
            return true
        }
        if selected.count == 3, selected.allSatisfy(numeric) { return (table, selected.map(\.id)) }
        let roles: [ColumnRole] = [.x, .y, .z]
        let assigned = roles.compactMap { role in table.columns.first { $0.role == role && numeric($0) } }
        return assigned.count == 3 ? (table, assigned.map(\.id)) : nil
    }

    static func createPlot3D(_ source: Plot3DSource, name: String, context: CommandContext) {
        var created: UUID?
        _ = context.project.perform(String(localized: "New 3D Plot")) { state in
            let id = try state.addFigure(name: name)
            state.figures[id]?.plot3D = Plot3D(source: source)
            created = id
        }
        if let created {
            if source.dependency != nil {
                context.workspace.openInSplit(.figure(created), state: context.state)
            } else {
                context.workspace.open(.figure(created), state: context.state)
            }
        }
    }
}

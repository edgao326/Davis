import AppKit
import DavisCore
import DavisIO
import SwiftUI

extension CommandDefinitions {
    // MARK: - Table

    static func tableCommands(into r: CommandRegistry) {
        let laterTable = CommandAvailability.disabled(
            String(localized: "This works once a cell selection exists in the table editor."))
        let needsTable = CommandAvailability.disabled(
            String(localized: "Open a table first."))
        r.register(
            AppCommand(
                id: "table.addColumn", title: String(localized: "Add Column"),
                menuPath: ["Table"], symbol: "plus.rectangle.on.rectangle",
                isEnabled: { ctx in activeTable(ctx) != nil ? .enabled : needsTable },
                run: { ctx in
                    guard let id = activeTable(ctx) else { return }
                    _ = ctx.project.perform(String(localized: "Add Column")) { state in
                        _ = try state.addColumn(table: id)
                    }
                }))
        let cellCommands: [(String, String)] = [
            ("table.insertColumnLeft", "Insert Column Left"),
            ("table.insertColumnRight", "Insert Column Right"),
            ("table.insertRowAbove", "Insert Row Above"),
            ("table.insertRowBelow", "Insert Row Below"),
            ("table.deleteColumns", "Delete Columns"),
            ("table.deleteRows", "Delete Rows"),
            ("table.clear", "Clear"),
        ]
        for spec in cellCommands {
            r.register(
                AppCommand(
                    id: spec.0, title: String(localized: .init(stringLiteral: spec.1)),
                    menuPath: ["Table"], section: 1,
                    isEnabled: { _ in laterTable }, run: { _ in }))
        }
        for spec in [
            ("table.role.x", "X"), ("table.role.y", "Y"), ("table.role.z", "Z"),
            ("table.role.xErr", "xErr"), ("table.role.yErr", "yErr"),
            ("table.role.label", "Label"), ("table.role.none", "None"),
        ] {
            r.register(
                AppCommand(
                    id: spec.0, title: String(localized: .init(stringLiteral: spec.1)),
                    menuPath: ["Table", "Role"],
                    isEnabled: { _ in laterTable }, run: { _ in }))
        }
        for spec in [
            ("table.type.numeric", "Numeric"), ("table.type.text", "Text"),
            ("table.type.date", "Date"),
        ] {
            r.register(
                AppCommand(
                    id: spec.0, title: String(localized: .init(stringLiteral: spec.1)),
                    menuPath: ["Table", "Type"], section: 1,
                    isEnabled: { _ in laterTable }, run: { _ in }))
        }
        for spec in [
            ("table.fillRowNumbers", "Row Numbers"),
            ("table.fillRandom", "Random Values"),
        ] {
            r.register(
                AppCommand(
                    id: spec.0, title: String(localized: .init(stringLiteral: spec.1)),
                    menuPath: ["Table", "Fill"], section: 2,
                    isEnabled: { _ in laterTable }, run: { _ in }))
        }
        r.register(
            AppCommand(
                id: "table.editFormula", title: String(localized: "Edit Formula…"),
                menuPath: ["Table"],
                shortcut: .init("=", modifiers: [.command, .option]),
                shortcutText: "⌥⌘=", section: 3,
                isEnabled: { _ in laterTable }, run: { _ in }))
        r.register(
            AppCommand(
                id: "table.sortColumns", title: String(localized: "Sort Columns…"),
                menuPath: ["Table"], section: 4,
                isEnabled: { _ in laterTable }, run: { _ in }))
        r.register(
            AppCommand(
                id: "table.sortTable", title: String(localized: "Sort Table…"),
                menuPath: ["Table"],
                isEnabled: { _ in laterTable }, run: { _ in }))
        for spec in [
            ("table.normalizeColumns", "Columns"),
            ("table.normalizeSelection", "Selection"),
        ] {
            r.register(
                AppCommand(
                    id: spec.0, title: String(localized: .init(stringLiteral: spec.1)),
                    menuPath: ["Table", "Normalize"], section: 5,
                    isEnabled: { _ in laterTable }, run: { _ in }))
        }
        for spec in [
            ("table.mask", "Mask"), ("table.unmask", "Unmask"),
            ("table.clearMasks", "Clear Masks"),
        ] {
            r.register(
                AppCommand(
                    id: spec.0, title: String(localized: .init(stringLiteral: spec.1)),
                    menuPath: ["Table"], section: 6,
                    isEnabled: { _ in laterTable }, run: { _ in }))
        }
        r.register(
            AppCommand(
                id: "table.dimensions", title: String(localized: "Dimensions…"),
                menuPath: ["Table"], section: 7,
                isEnabled: { _ in laterTable }, run: { _ in }))
        r.register(
            AppCommand(
                id: "table.convertToMatrix", title: String(localized: "Convert to Matrix"),
                menuPath: ["Table"],
                isEnabled: { ctx in activeTable(ctx) != nil ? .enabled : needsTable },
                run: { ctx in
                    guard let id = activeTable(ctx) else { return }
                    var matrixID = UUID()
                    _ = ctx.project.perform(String(localized: "Convert to Matrix")) { state in
                        matrixID = try state.tableToMatrix(table: id)
                    }
                    ctx.workspace.pruneTabs(state: ctx.state)
                    ctx.workspace.open(.matrix(matrixID), state: ctx.state)
                }))
    }

    private static func activeTable(_ ctx: CommandContext) -> UUID? {
        guard case .table(let id)? = ctx.activeItem else { return nil }
        return id
    }

    private static func activeMatrix(_ ctx: CommandContext) -> UUID? {
        guard case .matrix(let id)? = ctx.activeItem else { return nil }
        return id
    }

    // MARK: - Matrix

    static func matrixCommands(into r: CommandRegistry) {
        let needsMatrix = CommandAvailability.disabled(
            String(localized: "Open a matrix first."))
        let square = CommandAvailability.disabled(
            String(localized: "The matrix must be square."))
        func onMatrix(
            _ ctx: CommandContext,
            _ action: String,
            _ edit: (inout ProjectState, UUID) throws -> Void
        ) {
            guard let id = activeMatrix(ctx) else { return }
            _ = ctx.project.perform(action) { state in try edit(&state, id) }
        }
        r.register(
            AppCommand(
                id: "matrix.dimensions", title: String(localized: "Dimensions…"),
                menuPath: ["Matrix"],
                isEnabled: { ctx in
                    activeMatrix(ctx) != nil
                        ? .disabled(String(localized: "This sheet arrives with the matrix editor."))
                        : needsMatrix
                },
                run: { _ in }))
        r.register(
            AppCommand(
                id: "matrix.coordinates", title: String(localized: "Coordinates…"),
                menuPath: ["Matrix"],
                isEnabled: { ctx in
                    activeMatrix(ctx) != nil
                        ? .disabled(String(localized: "This sheet arrives with the matrix editor."))
                        : needsMatrix
                },
                run: { _ in }))
        r.register(
            AppCommand(
                id: "matrix.editFormula", title: String(localized: "Edit Formula…"),
                menuPath: ["Matrix"],
                shortcut: .init("=", modifiers: [.command, .option]),
                shortcutText: "⌥⌘=",
                isEnabled: { _ in
                    .disabled(
                        String(localized: "This works once a cell selection exists in the matrix editor."))
                },
                run: { _ in }))
        r.register(
            AppCommand(
                id: "matrix.transpose", title: String(localized: "Transpose"),
                menuPath: ["Matrix"], section: 1,
                isEnabled: { ctx in activeMatrix(ctx) != nil ? .enabled : needsMatrix },
                run: { ctx in
                    onMatrix(ctx, String(localized: "Transpose")) {
                        try $0.transpose(matrix: $1)
                    }
                }))
        r.register(
            AppCommand(
                id: "matrix.mirrorH", title: String(localized: "Mirror Horizontally"),
                menuPath: ["Matrix"],
                isEnabled: { ctx in activeMatrix(ctx) != nil ? .enabled : needsMatrix },
                run: { ctx in
                    onMatrix(ctx, String(localized: "Mirror Horizontally")) {
                        try $0.mirrorHorizontally(matrix: $1)
                    }
                }))
        r.register(
            AppCommand(
                id: "matrix.mirrorV", title: String(localized: "Mirror Vertically"),
                menuPath: ["Matrix"],
                isEnabled: { ctx in activeMatrix(ctx) != nil ? .enabled : needsMatrix },
                run: { ctx in
                    onMatrix(ctx, String(localized: "Mirror Vertically")) {
                        try $0.mirrorVertically(matrix: $1)
                    }
                }))
        r.register(
            AppCommand(
                id: "matrix.invert", title: String(localized: "Invert"),
                menuPath: ["Matrix"], section: 2,
                isEnabled: { ctx in
                    guard let id = activeMatrix(ctx), let matrix = ctx.state.matrices[id] else {
                        return needsMatrix
                    }
                    return matrix.rows == matrix.columns ? .enabled : square
                },
                run: { ctx in
                    onMatrix(ctx, String(localized: "Invert")) {
                        try $0.invert(matrix: $1)
                    }
                }))
        r.register(
            AppCommand(
                id: "matrix.determinant", title: String(localized: "Determinant"),
                menuPath: ["Matrix"],
                isEnabled: { ctx in
                    guard let id = activeMatrix(ctx), let matrix = ctx.state.matrices[id] else {
                        return needsMatrix
                    }
                    return matrix.rows == matrix.columns ? .enabled : square
                },
                run: { ctx in
                    guard let id = activeMatrix(ctx) else { return }
                    _ = ctx.project.perform(String(localized: "Determinant")) { state in
                        let value = try state.determinant(matrix: id)
                        let name = state.matrices[id]?.name ?? ""
                        let result = AnalysisResult(
                            title: String(localized: "Determinant"),
                            parameters: [
                                ParameterResult(
                                    name: "det", value: value, error: .nan)
                            ],
                            statistics: [:],
                            message: "")
                        if let index = state.results.firstIndex(where: {
                            $0.title == "Determinant of \(name)"
                        }) {
                            state.results[index].result = result
                        } else {
                            state.results.append(
                                ResultCard(
                                    title: "Determinant of \(name)", result: result))
                        }
                    }
                }))
        r.register(
            AppCommand(
                id: "matrix.showAsImage", title: String(localized: "Show as Image"),
                menuPath: ["Matrix"], section: 3,
                isEnabled: { _ in
                    .disabled(
                        String(localized: "The image view arrives in a later part."))
                },
                run: { _ in }))
        r.register(
            AppCommand(
                id: "matrix.convertToTable", title: String(localized: "Convert to Table"),
                menuPath: ["Matrix"],
                isEnabled: { ctx in activeMatrix(ctx) != nil ? .enabled : needsMatrix },
                run: { ctx in
                    guard let id = activeMatrix(ctx) else { return }
                    var tableID = UUID()
                    _ = ctx.project.perform(String(localized: "Convert to Table")) { state in
                        tableID = try state.matrixToTable(matrix: id)
                    }
                    ctx.workspace.pruneTabs(state: ctx.state)
                    ctx.workspace.open(.table(tableID), state: ctx.state)
                }))
    }

    // MARK: - Window & Help

    static func windowHelpCommands(into r: CommandRegistry) {
        r.register(
            AppCommand(
                id: "window.minimize", title: String(localized: "Minimize"),
                menuPath: ["Window"], shortcut: .init("m"), shortcutText: "⌘M",
                isEnabled: { ctx in
                    ctx.window != nil
                        ? .enabled : .disabled(String(localized: "No window is focused."))
                },
                run: { ctx in ctx.window?.miniaturize(nil) }))
        r.register(
            AppCommand(
                id: "window.zoom", title: String(localized: "Zoom"),
                menuPath: ["Window"],
                isEnabled: { ctx in
                    ctx.window != nil
                        ? .enabled : .disabled(String(localized: "No window is focused."))
                },
                run: { ctx in ctx.window?.zoom(nil) }))
        r.register(
            AppCommand(
                id: "window.welcome", title: String(localized: "Welcome to Davis"),
                menuPath: ["Window"],
                shortcut: .init("1", modifiers: [.command, .shift]),
                shortcutText: "⇧⌘1", section: 1,
                isEnabled: { _ in
                    .disabled(
                        String(localized: "The Welcome window arrives in a later part."))
                },
                run: { _ in }))
        r.register(
            AppCommand(
                id: "help.shortcuts", title: String(localized: "Keyboard Shortcuts"),
                menuPath: ["Help"],
                isEnabled: { _ in .enabled },
                run: { ctx in ctx.openShortcuts() }))
    }
}

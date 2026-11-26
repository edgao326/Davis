import AppKit
import DavisCore
import SwiftUI

extension CommandDefinitions {
    // MARK: - Matrix

    static func matrixCommands(into r: CommandRegistry) {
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
        for (id, title) in [
            ("matrix.dimensions", "Dimensions…"),
            ("matrix.coordinates", "Coordinates…"),
        ] {
            r.register(
                AppCommand(
                    id: id, title: String(localized: .init(stringLiteral: title)),
                    menuPath: ["Matrix"],
                    isEnabled: { ctx in
                        activeMatrix(ctx) != nil
                            ? .disabled(
                                String(
                                    localized: "This sheet arrives with the matrix editor."))
                            : needsMatrix
                    },
                    run: { _ in }))
        }
        r.register(
            AppCommand(
                id: "matrix.editFormula", title: String(localized: "Edit Formula…"),
                menuPath: ["Matrix"],
                shortcut: .init("=", modifiers: [.command, .option]),
                shortcutText: "⌥⌘=",
                isEnabled: { ctx in
                    activeMatrix(ctx) != nil
                        ? .disabled(
                            String(
                                localized: "The formula editor arrives with the matrix editor."))
                        : needsMatrix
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
}

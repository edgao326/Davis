import AppKit
import DavisCore
import SwiftUI

extension CommandDefinitions {
    // MARK: - Edit

    /// True when a table editor is focused and a cell selection exists.
    static func hasTableSelection(_ ctx: CommandContext) -> Bool {
        ctx.workspace.tableActions != nil && ctx.workspace.tableSelection != nil
    }

    static func editCommands(into r: CommandRegistry) {
        r.register(
            AppCommand(
                id: "edit.undo", title: String(localized: "Undo"),
                menuPath: ["Edit"], shortcut: .init("z"), shortcutText: "⌘Z",
                isEnabled: { ctx in
                    ctx.project.canUndo
                        ? .enabled : .disabled(String(localized: "Nothing to undo."))
                },
                run: { ctx in ctx.project.undo() }))
        r.register(
            AppCommand(
                id: "edit.redo", title: String(localized: "Redo"),
                menuPath: ["Edit"],
                shortcut: .init("z", modifiers: [.command, .shift]),
                shortcutText: "⇧⌘Z",
                isEnabled: { ctx in
                    ctx.project.canRedo
                        ? .enabled : .disabled(String(localized: "Nothing to redo."))
                },
                run: { ctx in ctx.project.redo() }))
        r.register(
            AppCommand(
                id: "edit.cut", title: String(localized: "Cut"),
                menuPath: ["Edit"], shortcut: .init("x"), shortcutText: "⌘X",
                section: 1,
                isEnabled: { ctx in
                    hasTableSelection(ctx) ? .enabled : needsCells("cut")
                },
                run: { ctx in ctx.workspace.tableActions?.copy(true) }))
        r.register(
            AppCommand(
                id: "edit.copy", title: String(localized: "Copy"),
                menuPath: ["Edit"], shortcut: .init("c"), shortcutText: "⌘C",
                section: 1,
                isEnabled: { ctx in
                    hasTableSelection(ctx) ? .enabled : needsCells("copy")
                },
                run: { ctx in ctx.workspace.tableActions?.copy(false) }))
        r.register(
            AppCommand(
                id: "edit.paste", title: String(localized: "Paste"),
                menuPath: ["Edit"], shortcut: .init("v"), shortcutText: "⌘V",
                section: 1,
                isEnabled: { ctx in
                    ctx.workspace.tableActions != nil
                        ? .enabled
                        : .disabled(String(localized: "Select a cell to paste at."))
                },
                run: { ctx in ctx.workspace.tableActions?.paste(false) }))
        r.register(
            AppCommand(
                id: "edit.pasteTransposed", title: String(localized: "Paste Transposed"),
                menuPath: ["Edit"],
                shortcut: .init("v", modifiers: [.command, .option]),
                shortcutText: "⌥⌘V",
                section: 1,
                isEnabled: { ctx in
                    ctx.workspace.tableActions != nil
                        ? .enabled
                        : .disabled(String(localized: "Select a cell to paste at."))
                },
                run: { ctx in ctx.workspace.tableActions?.paste(true) }))
        r.register(
            AppCommand(
                id: "edit.copyFigure", title: String(localized: "Copy Figure"),
                menuPath: ["Edit"],
                isEnabled: { ctx in
                    if case .figure = ctx.activeItem { return .enabled }
                    return .disabled(String(localized: "Open a figure first."))
                },
                run: { ctx in
                    guard case .figure(let id) = ctx.activeItem,
                        let fig = ctx.state.figures[id]
                    else { return }
                    FigureExportActions.copyFigureToPasteboard(figure: fig, state: ctx.state)
                }))
        r.register(
            AppCommand(
                id: "edit.delete", title: String(localized: "Delete"),
                menuPath: ["Edit"], section: 1,
                isEnabled: { ctx in
                    if ctx.workspace.selection == ctx.state.notebookNode {
                        return .disabled(String(localized: "Remove individual blocks in the Notebook."))
                    }
                    if let node = ctx.workspace.selection, !node.isFolder { return .enabled }
                    if let node = ctx.workspace.selection, node.isFolder,
                        node.id != ctx.state.rootFolder
                    {
                        return .enabled
                    }
                    return needsSelection
                },
                run: { ctx in
                    guard let node = ctx.workspace.selection else { return }
                    _ = ctx.project.perform(String(localized: "Delete")) { state in
                        try state.delete(node)
                    }
                    ctx.workspace.pruneTabs(state: ctx.state)
                }))
        r.register(
            AppCommand(
                id: "edit.selectAll", title: String(localized: "Select All"),
                menuPath: ["Edit"], shortcut: .init("a"), shortcutText: "⌘A",
                section: 2,
                isEnabled: { ctx in
                    ctx.workspace.tableActions != nil
                        ? .enabled
                        : .disabled(String(localized: "Open a table to select everything."))
                },
                run: { ctx in ctx.workspace.tableActions?.selectAll() }))
        r.register(
            AppCommand(
                id: "edit.duplicate", title: String(localized: "Duplicate"),
                menuPath: ["Edit"], shortcut: .init("d"), shortcutText: "⌘D",
                section: 2,
                isEnabled: { ctx in
                    if ctx.workspace.selection == ctx.state.notebookNode {
                        return .disabled(String(localized: "Each project has one Notebook."))
                    }
                    if let node = ctx.workspace.selection, !node.isFolder { return .enabled }
                    return needsSelection
                },
                run: { ctx in
                    guard let node = ctx.workspace.selection else { return }
                    _ = ctx.project.perform(String(localized: "Duplicate")) { state in
                        _ = try state.duplicate(node)
                    }
                }))
        r.register(
            AppCommand(
                id: "edit.find", title: String(localized: "Find…"),
                menuPath: ["Edit"], shortcut: .init("f"), shortcutText: "⌘F",
                section: 3,
                isEnabled: { ctx in
                    switch ctx.activeItem {
                    case .table, .note:
                        return .enabled
                    default:
                        return .disabled(
                            String(localized: "Open a table or note to find text."))
                    }
                },
                run: { ctx in
                    ctx.workspace.findBarVisible = true
                }))
        r.register(
            AppCommand(
                id: "edit.goToCell", title: String(localized: "Go to Cell…"),
                menuPath: ["Edit"],
                shortcut: .init("g", modifiers: [.control]),
                shortcutText: "⌃G",
                isEnabled: { ctx in
                    ctx.workspace.tableActions != nil ? .enabled : needsTable
                },
                run: { ctx in
                    ctx.workspace.sheetRequest = .goToCell
                    ctx.workspace.tableActions?.goToCell()
                }))
    }
}

import AppKit
import DavisCore
import DavisIO
import SwiftUI

/// Registers every command of this part (UI §16: File, Edit, View, Table,
/// Matrix, Window, Help minus the later-part items). Menus, toolbar, context
/// menus and the palette all read this registry (architecture §12).
public enum CommandDefinitions {
    private static let laterTable = CommandAvailability.disabled(
        String(localized: "This works once a cell selection exists in the table editor."))
    private static let laterFind = CommandAvailability.disabled(
        String(localized: "Searching arrives with the editors."))
    private static let needsSelection = CommandAvailability.disabled(
        String(localized: "Select an item in the sidebar first."))
    private static let needsFigure = CommandAvailability.disabled(
        String(localized: "Open a figure first."))
    private static let needsTable = CommandAvailability.disabled(
        String(localized: "Open a table first."))
    private static let needsMatrix = CommandAvailability.disabled(
        String(localized: "Open a matrix first."))
    private static let needsSplit = CommandAvailability.disabled(
        String(localized: "No split is open."))
    private static let laterImage = CommandAvailability.disabled(
        String(localized: "Image import arrives with the import sheet."))

    /// Registers every command into `registry`.
    public static func registerAll(into registry: CommandRegistry) {
        fileCommands(into: registry)
        editCommands(into: registry)
        viewCommands(into: registry)
        tableCommands(into: registry)
        matrixCommands(into: registry)
        windowHelpCommands(into: registry)
    }

    // MARK: - File

    private static func fileCommands(into r: CommandRegistry) {
        r.register(
            AppCommand(
                id: "file.new", title: String(localized: "New Project"),
                menuPath: ["File"], shortcut: .init("n"), shortcutText: "⌘N",
                needsContext: false,
                isEnabled: { _ in .enabled },
                run: { _ in
                    NSDocumentController.shared.newDocument(nil)
                }))
        r.register(
            AppCommand(
                id: "file.newTable", title: String(localized: "Table"),
                menuPath: ["File", "New"], shortcut: .init("t"), shortcutText: "⌘T",
                symbol: "tablecells",
                isEnabled: { _ in .enabled },
                run: { ctx in
                    var id = UUID()
                    _ = ctx.project.perform(String(localized: "New Table")) { state in
                        id = try state.addTable(name: "Table1")
                    }
                    ctx.workspace.open(.table(id), state: ctx.state)
                }))
        r.register(
            AppCommand(
                id: "file.newMatrix", title: String(localized: "Matrix"),
                menuPath: ["File", "New"],
                shortcut: .init("m", modifiers: [.command, .control]),
                shortcutText: "⌃⌘M", symbol: "square.grid.3x3",
                isEnabled: { _ in .enabled },
                run: { ctx in
                    var id = UUID()
                    _ = ctx.project.perform(String(localized: "New Matrix")) { state in
                        id = try state.addMatrix(name: "Matrix1")
                    }
                    ctx.workspace.open(.matrix(id), state: ctx.state)
                }))
        r.register(
            AppCommand(
                id: "file.newNote", title: String(localized: "Note"),
                menuPath: ["File", "New"],
                shortcut: .init("n", modifiers: [.command, .option]),
                shortcutText: "⌥⌘N", symbol: "doc.text",
                isEnabled: { _ in .enabled },
                run: { ctx in
                    var id = UUID()
                    _ = ctx.project.perform(String(localized: "New Note")) { state in
                        id = try state.addNote(name: "Notes")
                    }
                    ctx.workspace.open(.note(id), state: ctx.state)
                }))
        r.register(
            AppCommand(
                id: "file.newFolder", title: String(localized: "Folder"),
                menuPath: ["File", "New"],
                shortcut: .init("n", modifiers: [.command, .shift]),
                shortcutText: "⇧⌘N", symbol: "folder",
                isEnabled: { _ in .enabled },
                run: { ctx in
                    _ = ctx.project.perform(String(localized: "New Folder")) { state in
                        _ = try state.addFolder(name: "New Folder")
                    }
                }))
        r.register(
            AppCommand(
                id: "file.open", title: String(localized: "Open…"),
                menuPath: ["File"], shortcut: .init("o"), shortcutText: "⌘O",
                section: 1, needsContext: false,
                isEnabled: { _ in .enabled },
                run: { _ in
                    NSDocumentController.shared.openDocument(nil)
                }))
        r.register(
            AppCommand(
                id: "file.noRecent", title: String(localized: "No Recent Projects"),
                menuPath: ["File", "Open Recent"],
                isEnabled: { _ in .disabled("") }, run: { _ in }))
        r.register(
            AppCommand(
                id: "file.closeTab", title: String(localized: "Close Tab"),
                menuPath: ["File"],
                shortcut: .init("w"), shortcutText: "⌘W", section: 2,
                isEnabled: { ctx in
                    ctx.activeItem != nil
                        ? .enabled
                        : .disabled(String(localized: "No tab is open."))
                },
                run: { ctx in
                    ctx.workspace.closeActiveTab()
                }))
        r.register(
            AppCommand(
                id: "file.closeProject", title: String(localized: "Close Project"),
                menuPath: ["File"],
                shortcut: .init("w", modifiers: [.command, .shift]),
                shortcutText: "⇧⌘W",
                isEnabled: { ctx in
                    ctx.window != nil
                        ? .enabled : .disabled(String(localized: "No window is focused."))
                },
                run: { ctx in ctx.window?.performClose(nil) }))
        r.register(
            AppCommand(
                id: "file.save", title: String(localized: "Save"),
                menuPath: ["File"], shortcut: .init("s"), shortcutText: "⌘S",
                section: 3,
                isEnabled: { _ in .enabled },
                run: { _ in
                    NSApp.sendAction(#selector(NSDocument.save(_:)), to: nil, from: nil)
                }))
        r.register(
            AppCommand(
                id: "file.duplicateDocument", title: String(localized: "Duplicate"),
                menuPath: ["File"],
                isEnabled: { _ in .enabled },
                run: { _ in
                    NSApp.sendAction(#selector(NSDocument.duplicate(_:)), to: nil, from: nil)
                }))
        r.register(
            AppCommand(
                id: "file.renameDocument", title: String(localized: "Rename…"),
                menuPath: ["File"],
                isEnabled: { _ in .enabled },
                run: { _ in
                    NSApp.sendAction(#selector(NSDocument.rename(_:)), to: nil, from: nil)
                }))
        r.register(
            AppCommand(
                id: "file.moveDocument", title: String(localized: "Move To…"),
                menuPath: ["File"],
                isEnabled: { _ in .enabled },
                run: { _ in
                    NSApp.sendAction(#selector(NSDocument.move(_:)), to: nil, from: nil)
                }))
        r.register(
            AppCommand(
                id: "file.revert", title: String(localized: "Last Saved"),
                menuPath: ["File", "Revert To"],
                isEnabled: { _ in .enabled },
                run: { _ in
                    NSApp.sendAction(
                        #selector(NSDocument.revertToSaved(_:)), to: nil, from: nil)
                }))
        r.register(
            AppCommand(
                id: "file.importData", title: String(localized: "Import Data…"),
                menuPath: ["File"],
                shortcut: .init("i", modifiers: [.command, .shift]),
                shortcutText: "⇧⌘I", symbol: "square.and.arrow.down", section: 4,
                isEnabled: { _ in .enabled },
                run: { ctx in CommandHelpers.importData(ctx) }))
        r.register(
            AppCommand(
                id: "file.importImage", title: String(localized: "Import Image as Matrix…"),
                menuPath: ["File"],
                isEnabled: { _ in laterImage }, run: { _ in }))
        r.register(
            AppCommand(
                id: "file.exportCSV", title: String(localized: "Table as CSV…"),
                menuPath: ["File", "Export"],
                isEnabled: { ctx in
                    ctx.activeItem.flatMap { ref -> UUID? in
                        if case .table(let id) = ref { return id }
                        return nil
                    } != nil ? .enabled : needsTable
                },
                run: { ctx in CommandHelpers.export(ctx, format: .csv) }))
        r.register(
            AppCommand(
                id: "file.exportLatex", title: String(localized: "Table as LaTeX…"),
                menuPath: ["File", "Export"],
                isEnabled: { ctx in
                    ctx.activeItem.flatMap { ref -> UUID? in
                        if case .table(let id) = ref { return id }
                        return nil
                    } != nil ? .enabled : needsTable
                },
                run: { ctx in CommandHelpers.export(ctx, format: .latex) }))
        r.register(
            AppCommand(
                id: "file.exportResults", title: String(localized: "Results…"),
                menuPath: ["File", "Export"],
                isEnabled: { ctx in
                    ctx.state.results.isEmpty
                        ? .disabled(String(localized: "No results to export."))
                        : .enabled
                },
                run: { ctx in CommandHelpers.exportResults(ctx) }))
        r.register(
            AppCommand(
                id: "file.pageSetup", title: String(localized: "Page Setup…"),
                menuPath: ["File"], section: 5,
                isEnabled: { _ in .enabled },
                run: { _ in NSPageLayout().runModal() }))
    }

    // MARK: - Edit

    private static func editCommands(into r: CommandRegistry) {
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
        for spec in [
            ("edit.cut", "Cut", KeyboardShortcut("x"), "⌘X"),
            ("edit.copy", "Copy", KeyboardShortcut("c"), "⌘C"),
            ("edit.paste", "Paste", KeyboardShortcut("v"), "⌘V"),
            (
                "edit.pasteTransposed", "Paste Transposed",
                KeyboardShortcut("v", modifiers: [.command, .option]), "⌥⌘V"
            ),
        ] {
            r.register(
                AppCommand(
                    id: spec.0, title: String(localized: .init(stringLiteral: spec.1)),
                    menuPath: ["Edit"], shortcut: spec.2, shortcutText: spec.3,
                    section: 1,
                    isEnabled: { _ in laterTable }, run: { _ in }))
        }
        r.register(
            AppCommand(
                id: "edit.delete", title: String(localized: "Delete"),
                menuPath: ["Edit"], section: 1,
                isEnabled: { ctx in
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
                isEnabled: { _ in laterTable }, run: { _ in }))
        r.register(
            AppCommand(
                id: "edit.duplicate", title: String(localized: "Duplicate"),
                menuPath: ["Edit"], shortcut: .init("d"), shortcutText: "⌘D",
                section: 2,
                isEnabled: { ctx in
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
                isEnabled: { _ in laterFind }, run: { _ in }))
        r.register(
            AppCommand(
                id: "edit.goToCell", title: String(localized: "Go to Cell…"),
                menuPath: ["Edit"],
                shortcut: .init("g", modifiers: [.control]),
                shortcutText: "⌃G",
                isEnabled: { _ in laterFind }, run: { _ in }))
    }

    // MARK: - View

    private static func viewCommands(into r: CommandRegistry) {
        r.register(
            AppCommand(
                id: "view.showSidebar", title: String(localized: "Show Sidebar"),
                menuPath: ["View"],
                shortcut: .init("s", modifiers: [.command, .control]),
                shortcutText: "⌃⌘S", symbol: "sidebar.left",
                isEnabled: { _ in .enabled },
                run: { ctx in ctx.workspace.sidebarVisible.toggle() }))
        r.register(
            AppCommand(
                id: "view.showInspector", title: String(localized: "Show Inspector"),
                menuPath: ["View"],
                shortcut: .init("i", modifiers: [.command, .option]),
                shortcutText: "⌥⌘I", symbol: "sidebar.right",
                isEnabled: { _ in .enabled },
                run: { ctx in ctx.workspace.inspectorVisible.toggle() }))
        r.register(
            AppCommand(
                id: "view.showPanel", title: String(localized: "Show Panel"),
                menuPath: ["View"],
                shortcut: .init("y", modifiers: [.command, .shift]),
                shortcutText: "⇧⌘Y",
                isEnabled: { _ in .enabled },
                run: { ctx in ctx.workspace.panelVisible.toggle() }))
        r.register(
            AppCommand(
                id: "view.openInSplit", title: String(localized: "Open in Split"),
                menuPath: ["View"], shortcut: .init("\\"), shortcutText: "⌘\\",
                symbol: "rectangle.split.2x1", section: 1,
                isEnabled: { ctx in
                    ctx.workspace.selection != nil
                        ? .enabled : needsSelection
                },
                run: { ctx in
                    if let node = ctx.workspace.selection {
                        ctx.workspace.openInSplit(node, state: ctx.state)
                    }
                }))
        r.register(
            AppCommand(
                id: "view.closeSplit", title: String(localized: "Close Split"),
                menuPath: ["View"],
                isEnabled: { ctx in
                    ctx.workspace.splitVisible
                        ? .enabled : needsSplit
                },
                run: { ctx in ctx.workspace.closeSplit() }))
        r.register(
            AppCommand(
                id: "view.nextTab", title: String(localized: "Next Tab"),
                menuPath: ["View"],
                shortcut: .init(.tab, modifiers: [.control]),
                shortcutText: "⌃⇥",
                isEnabled: { ctx in
                    ctx.activeItem != nil
                        ? .enabled : .disabled(String(localized: "No tab is open."))
                },
                run: { ctx in ctx.workspace.selectNextTab() }))
        r.register(
            AppCommand(
                id: "view.previousTab", title: String(localized: "Previous Tab"),
                menuPath: ["View"],
                shortcut: .init(.tab, modifiers: [.control, .shift]),
                shortcutText: "⌃⇧⇥",
                isEnabled: { ctx in
                    ctx.activeItem != nil
                        ? .enabled : .disabled(String(localized: "No tab is open."))
                },
                run: { ctx in ctx.workspace.selectPreviousTab() }))
        for spec in [
            ("view.zoomIn", "Zoom In", KeyboardShortcut("+"), "⌘+"),
            ("view.zoomOut", "Zoom Out", KeyboardShortcut("-"), "⌘-"),
            ("view.zoomFit", "Zoom to Fit", KeyboardShortcut("0"), "⌘0"),
        ] {
            r.register(
                AppCommand(
                    id: spec.0, title: String(localized: .init(stringLiteral: spec.1)),
                    menuPath: ["View"], shortcut: spec.2, shortcutText: spec.3,
                    section: 2,
                    isEnabled: { _ in needsFigure }, run: { _ in }))
        }
        r.register(
            AppCommand(
                id: "view.showComments", title: String(localized: "Show Column Comments"),
                menuPath: ["View"], section: 3,
                isEnabled: { _ in laterTable }, run: { _ in }))
        r.register(
            AppCommand(
                id: "view.quickActions", title: String(localized: "Quick Actions…"),
                menuPath: ["View"], shortcut: .init("k"), shortcutText: "⌘K",
                symbol: "sparkle.magnifyingglass", section: 4,
                isEnabled: { _ in .enabled },
                run: { ctx in ctx.showPalette() }))
        r.register(
            AppCommand(
                id: "view.fullScreen", title: String(localized: "Enter Full Screen"),
                menuPath: ["View"],
                shortcut: .init("f", modifiers: [.command, .control]),
                shortcutText: "⌃⌘F", section: 5,
                isEnabled: { ctx in
                    ctx.window != nil
                        ? .enabled : .disabled(String(localized: "No window is focused."))
                },
                run: { ctx in ctx.window?.toggleFullScreen(nil) }))
    }

}

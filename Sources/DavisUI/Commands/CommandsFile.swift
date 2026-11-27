import AppKit
import DavisCore
import DavisIO
import SwiftUI

extension CommandDefinitions {
    // MARK: - File

    static func fileCommands(into r: CommandRegistry) {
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
                    CommandHelpers.openAnyFile(
                        workspace: CommandRunner.contextProvider()?.workspace)
                }))
        for sample in SampleCatalog.all {
            let sid = sample.id
            r.register(
                AppCommand(
                    id: "file.openSample.\(sid)", title: sample.title,
                    menuPath: ["File", "Open Sample"],
                    section: 1, needsContext: false,
                    isEnabled: { _ in .enabled },
                    run: { _ in
                        LaunchCoordinator.shared.openSample(id: sid)
                    }))
        }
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
                    ctx.activeItem != nil ? .enabled : noTab
                },
                run: { ctx in
                    guard let active = ctx.activeItem else { return }
                    MainActor.assumeIsolated {
                        TabClosing.request(
                            active, pane: ctx.workspace.focusedPane, project: ctx.project,
                            workspace: ctx.workspace, window: ctx.window)
                    }
                }))
        r.register(
            AppCommand(
                id: "file.closeProject", title: String(localized: "Close Project"),
                menuPath: ["File"],
                shortcut: .init("w", modifiers: [.command, .shift]),
                shortcutText: "⇧⌘W",
                isEnabled: { ctx in ctx.window != nil ? .enabled : noWindow },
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
        for spec in [
            ("file.duplicateDocument", "Duplicate", #selector(NSDocument.duplicate(_:))),
            ("file.renameDocument", "Rename…", #selector(NSDocument.rename(_:))),
            ("file.moveDocument", "Move To…", #selector(NSDocument.move(_:))),
        ] {
            r.register(
                AppCommand(
                    id: spec.0, title: String(localized: .init(stringLiteral: spec.1)),
                    menuPath: ["File"],
                    isEnabled: { _ in .enabled },
                    run: { _ in NSApp.sendAction(spec.2, to: nil, from: nil) }))
        }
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
                id: "file.importSciprj", title: String(localized: "Import SciDAVis Project…"),
                menuPath: ["File"], section: 4, needsContext: false,
                isEnabled: { _ in .enabled },
                run: { _ in
                    let panel = NSOpenPanel()
                    panel.allowedContentTypes = []
                    panel.canChooseDirectories = false
                    panel.allowsMultipleSelection = false
                    panel.message = String(localized: "Choose a SciDAVis .sciprj or .sciprj.gz project.")
                    guard panel.runModal() == .OK, let url = panel.url else { return }
                    do {
                        let (_, report) = try SciprjReader.read(url: url)
                        LaunchCoordinator.shared.openLegacyProject(url)
                        let alert = NSAlert()
                        alert.messageText = String(localized: "SciDAVis Project Imported")
                        alert.informativeText = report.summarySentence
                        alert.runModal()
                    } catch {
                        let alert = NSAlert()
                        alert.messageText = String(localized: "Could Not Import Project")
                        alert.informativeText = error.localizedDescription
                        alert.runModal()
                    }
                }))
        r.register(
            AppCommand(
                id: "file.importImage", title: String(localized: "Import Image as Matrix…"),
                menuPath: ["File"],
                isEnabled: { _ in .enabled },
                run: { ctx in CommandHelpers.importImage(ctx) }))
        r.register(
            AppCommand(
                id: "file.exportCSV", title: String(localized: "Table as CSV…"),
                menuPath: ["File", "Export"],
                isEnabled: { ctx in activeTable(ctx) != nil ? .enabled : needsTable },
                run: { ctx in CommandHelpers.export(ctx, format: .csv) }))
        r.register(
            AppCommand(
                id: "file.exportLatex", title: String(localized: "Table as LaTeX…"),
                menuPath: ["File", "Export"],
                isEnabled: { ctx in activeTable(ctx) != nil ? .enabled : needsTable },
                run: { ctx in CommandHelpers.export(ctx, format: .latex) }))
        r.register(
            AppCommand(
                id: "file.exportResults", title: String(localized: "Results…"),
                menuPath: ["File", "Export"],
                isEnabled: { ctx in
                    ctx.state.results.isEmpty
                        ? .disabled(String(localized: "There are no results to export."))
                        : .enabled
                },
                run: { ctx in CommandHelpers.exportResults(ctx) }))
        r.register(
            AppCommand(
                id: "file.exportFigure", title: String(localized: "Figure…"),
                menuPath: ["File", "Export"],
                isEnabled: { ctx in
                    if case .figure = ctx.activeItem { return .enabled }
                    return .disabled(String(localized: "Open a figure first."))
                },
                run: { ctx in
                    guard case .figure(let id) = ctx.activeItem,
                        let fig = ctx.state.figures[id]
                    else { return }
                    FigureExportActions.presentExportSheet(
                        figure: fig, state: ctx.state, window: ctx.window)
                }))
        r.register(
            AppCommand(
                id: "file.exportAllFigures", title: String(localized: "All Figures…"),
                menuPath: ["File", "Export"],
                isEnabled: { ctx in
                    ctx.state.figures.isEmpty
                        ? .disabled(String(localized: "There are no figures to export."))
                        : .enabled
                },
                run: { ctx in
                    FigureExportActions.exportAllFigures(state: ctx.state)
                }))
        r.register(
            AppCommand(
                id: "file.pageSetup", title: String(localized: "Page Setup…"),
                menuPath: ["File"], section: 5,
                isEnabled: { _ in .enabled },
                run: { _ in NSPageLayout().runModal() }))
        r.register(
            AppCommand(
                id: "file.print", title: String(localized: "Print…"),
                menuPath: ["File"], shortcut: .init("p"), shortcutText: "⌘P",
                isEnabled: { ctx in
                    if case .figure = ctx.activeItem { return .enabled }
                    return .disabled(String(localized: "Open a figure to print."))
                },
                run: { ctx in
                    guard case .figure(let id) = ctx.activeItem,
                        let fig = ctx.state.figures[id]
                    else { return }
                    FigureExportActions.printFigure(
                        figure: fig, state: ctx.state, window: ctx.window)
                }))
    }
}

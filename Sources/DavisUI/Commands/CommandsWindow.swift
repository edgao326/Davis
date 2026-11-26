import AppKit
import DavisCore
import SwiftUI

extension CommandDefinitions {
    // MARK: - Window & Help

    static func windowHelpCommands(into r: CommandRegistry) {
        r.register(
            AppCommand(
                id: "window.minimize", title: String(localized: "Minimize"),
                menuPath: ["Window"], shortcut: .init("m"), shortcutText: "⌘M",
                isEnabled: { ctx in ctx.window != nil ? .enabled : noWindow },
                run: { ctx in ctx.window?.miniaturize(nil) }))
        r.register(
            AppCommand(
                id: "window.zoom", title: String(localized: "Zoom"),
                menuPath: ["Window"],
                isEnabled: { ctx in ctx.window != nil ? .enabled : noWindow },
                run: { ctx in ctx.window?.zoom(nil) }))
        r.register(
            AppCommand(
                id: "window.welcome", title: String(localized: "Welcome to Davis"),
                menuPath: ["Window"],
                shortcut: .init("1", modifiers: [.command, .shift]),
                shortcutText: "⇧⌘1", section: 1, needsContext: false,
                isEnabled: { _ in .enabled },
                run: { _ in
                    LaunchCoordinator.shared.showWelcome()
                }))
        r.register(
            AppCommand(
                id: "help.shortcuts", title: String(localized: "Keyboard Shortcuts"),
                menuPath: ["Help"],
                isEnabled: { _ in .enabled },
                run: { ctx in ctx.openShortcuts() }))
        for item in TutorialSummaries.all {
            let tid = item.id
            r.register(
                AppCommand(
                    id: "help.tutorial.\(tid)", title: item.title,
                    menuPath: ["Help", "Tutorials"],
                    section: 1, needsContext: false,
                    isEnabled: { _ in .enabled },
                    run: { _ in
                        LaunchCoordinator.shared.startTutorial(id: tid)
                    }))
        }
    }
}

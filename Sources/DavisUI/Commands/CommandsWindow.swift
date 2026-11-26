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

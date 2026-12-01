import AppKit
import DavisCore
import SwiftUI

extension CommandDefinitions {
    // MARK: - View

    static func viewCommands(into r: CommandRegistry) {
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
        r.register(AppCommand(
            id: "view.results", title: String(localized: "Open Results"), menuPath: ["View"],
            isEnabled: { _ in .enabled },
            run: { ctx in
                ctx.workspace.panelTab = "Results"
                ctx.workspace.panelVisible = true
            }
        ))
        r.register(
            AppCommand(
                id: "view.openInSplit", title: String(localized: "Open in Split"),
                menuPath: ["View"], shortcut: .init("\\"), shortcutText: "⌘\\",
                symbol: "rectangle.split.2x1", section: 1,
                isEnabled: { ctx in
                    ctx.workspace.selection != nil ? .enabled : needsSelection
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
                    ctx.workspace.splitVisible ? .enabled : needsSplit
                },
                run: { ctx in ctx.workspace.closeSplit() }))
        r.register(
            AppCommand(
                id: "view.nextTab", title: String(localized: "Next Tab"),
                menuPath: ["View"],
                shortcut: .init(.tab, modifiers: [.control]),
                shortcutText: "⌃⇥",
                isEnabled: { ctx in ctx.activeItem != nil ? .enabled : noTab },
                run: { ctx in ctx.workspace.selectNextTab() }))
        r.register(
            AppCommand(
                id: "view.previousTab", title: String(localized: "Previous Tab"),
                menuPath: ["View"],
                shortcut: .init(.tab, modifiers: [.control, .shift]),
                shortcutText: "⌃⇧⇥",
                isEnabled: { ctx in ctx.activeItem != nil ? .enabled : noTab },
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
                    isEnabled: { ctx in
                        guard case .figure(let id) = ctx.activeItem, ctx.state.figures[id] != nil
                        else { return needsFigure }
                        return .enabled
                    },
                    run: { ctx in
                        switch spec.0 {
                        case "view.zoomIn": ctx.workspace.figureActions?.zoomIn()
                        case "view.zoomOut": ctx.workspace.figureActions?.zoomOut()
                        default: ctx.workspace.figureActions?.zoomToFit()
                        }
                    }))
        }
        r.register(
            AppCommand(
                id: "view.showComments", title: String(localized: "Show Column Comments"),
                menuPath: ["View"], section: 3,
                isEnabled: { ctx in activeTable(ctx) != nil ? .enabled : needsTable },
                run: { ctx in
                    guard let id = activeTable(ctx),
                        let table = ctx.state.tables[id]
                    else { return }
                    _ = ctx.project.perform(
                        table.showComments
                            ? String(localized: "Hide Column Comments")
                            : String(localized: "Show Column Comments")
                    ) { state in
                        var t = table
                        t.showComments.toggle()
                        state.tables[id] = t
                    }
                }))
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
                isEnabled: { ctx in ctx.window != nil ? .enabled : noWindow },
                run: { ctx in ctx.window?.toggleFullScreen(nil) }))
        for appearance in AppAppearance.allCases {
            r.register(
                AppCommand(
                    id: "view.appearance.\(appearance.rawValue)", title: appearance.title,
                    menuPath: ["View", "Appearance"], section: 5,
                    displayTitle: String(localized: "Appearance: \(appearance.title)"),
                    needsContext: false,
                    isEnabled: { _ in .enabled },
                    run: { _ in AppSettings.shared.appearance = appearance }))
        }
    }
}

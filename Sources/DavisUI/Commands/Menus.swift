import SwiftUI

/// The menu bar, generated from `CommandRegistry.standard`: File items split
/// across the system placements, Table, Matrix, and Plot as top-level menus, View
/// additions in the sidebar placement, Window and Help in theirs.
public struct DavisCommands: Commands {
    @FocusedValue(\.commandContext) private var context: CommandContext?

    public init() {}

    private var registry: CommandRegistry { .standard }

    public var body: some Commands {
        CommandGroup(replacing: .newItem) {
            MenuSection(
                items: fileItems { item in
                    (item.submenus == ["New"] || item.submenus == ["Open Recent"]
                        || item.submenus == ["Open Sample"])
                        || (item.submenus.isEmpty && item.section <= 1)
                }, context: context)
        }
        CommandGroup(replacing: .saveItem) {
            MenuSection(
                items: fileItems { item in
                    item.submenus == ["Revert To"]
                        || (item.submenus.isEmpty && item.section >= 2 && item.section <= 3)
                }, context: context)
        }
        CommandGroup(replacing: .importExport) {
            MenuSection(
                items: fileItems { item in
                    item.submenus == ["Export"]
                        || (item.submenus.isEmpty && item.section == 4)
                }, context: context)
        }
        CommandGroup(replacing: .printItem) {
            MenuSection(
                items: fileItems { $0.section == 5 && $0.submenus.isEmpty },
                context: context)
        }
        CommandGroup(replacing: .undoRedo) {
            MenuSection(
                items: menuCommands("Edit") { $0.id.hasPrefix("edit.undo") || $0.id.hasPrefix("edit.redo") },
                context: context)
        }
        CommandGroup(replacing: .pasteboard) {
            MenuSection(
                items: menuCommands("Edit") {
                    !$0.id.hasPrefix("edit.undo") && !$0.id.hasPrefix("edit.redo")
                }, context: context)
        }
        CommandGroup(replacing: .sidebar) {
            MenuSection(
                items: menuCommands("View") { $0.id != "view.fullScreen" },
                context: context)
        }
        CommandMenu("Table") {
            MenuSection(items: menuCommands("Table") { _ in true }, context: context)
        }
        CommandMenu("Matrix") {
            MenuSection(items: menuCommands("Matrix") { _ in true }, context: context)
        }
        AuxCommands(context: _context)
    }

    private func fileItems(_ include: (AppCommand) -> Bool) -> [AppCommand] {
        registry.menuItems("File").filter(include)
    }

    private func menuCommands(
        _ menu: String,
        _ include: (AppCommand) -> Bool
    ) -> [AppCommand] {
        registry.menuItems(menu).filter(include)
    }
}

/// One menu's items: separators between sections, submenus for shared
/// submenu paths, keyboard shortcuts and disabled reasons from the registry.
struct MenuSection: View {
    let items: [AppCommand]
    let context: CommandContext?

    var body: some View {
        ForEach(Array(rows().enumerated()), id: \.offset) { index, row in
            if index > 0, row.section != rows()[index - 1].section {
                Divider()
            }
            switch row {
            case .item(let command):
                CommandMenuButton(command: command, context: context)
            case .submenu(let title, let commands):
                Menu(title) {
                    ForEach(commands, id: \.id) { command in
                        CommandMenuButton(command: command, context: context)
                    }
                }
            }
        }
    }

    private enum Row {
        case item(AppCommand)
        case submenu(String, [AppCommand])

        var section: Int {
            switch self {
            case .item(let command): return command.section
            case .submenu(_, let commands): return commands.first?.section ?? 0
            }
        }
    }

    /// Registration order kept; items sharing a submenu path fold into one
    /// `Menu` at the position of the first member.
    private func rows() -> [Row] {
        var rows: [Row] = []
        var seen: [String: Int] = [:]
        for command in items {
            guard let first = command.submenus.first else {
                rows.append(.item(command))
                continue
            }
            if let index = seen[first] {
                if case .submenu(let title, var commands) = rows[index] {
                    commands.append(command)
                    rows[index] = .submenu(title, commands)
                }
            } else {
                seen[first] = rows.count
                rows.append(.submenu(first, [command]))
            }
        }
        return rows
    }
}

/// One menu item: title, shortcut, enabled-state and tooltip from the command.
struct CommandMenuButton: View {
    let command: AppCommand
    let context: CommandContext?

    var body: some View {
        let availability = availability()
        Button(command.title) {
            if let context {
                CommandRegistry.run(
                    command.id, registry: .standard,
                    context: context)
            } else if !command.needsContext {
                let fallback = CommandContext(
                    project: ProjectModel(), workspace: WorkspaceModel(), window: nil)
                CommandRegistry.run(
                    command.id, registry: .standard,
                    context: fallback)
            }
        }
        .disabled(!availability.isEnabled)
        .help(reason(availability) ?? "")
        .keyboardShortcut(command.shortcut)
    }

    private func availability() -> CommandAvailability {
        guard let context else {
            return command.needsContext ? .disabled("") : .enabled
        }
        return command.isEnabled(context)
    }

    private func reason(_ availability: CommandAvailability) -> String? {
        if case .disabled(let reason) = availability, !reason.isEmpty {
            return reason
        }
        return nil
    }
}

/// Plot, Figure, Analysis, Statistics, Window, and Help additions — nested because
/// `CommandsBuilder` caps the number of top-level command groups.
struct AuxCommands: Commands {
    @FocusedValue(\.commandContext) var context: CommandContext?

    var body: some Commands {
        CommandMenu("Plot") {
            MenuSection(items: menuCommands("Plot") { _ in true }, context: context)
        }
        CommandMenu("Figure") {
            MenuSection(items: menuCommands("Figure") { _ in true }, context: context)
        }
        CommandMenu("Analysis") {
            MenuSection(items: menuCommands("Analysis") { _ in true }, context: context)
        }
        CommandMenu("Statistics") {
            MenuSection(items: CommandRegistry.standard.menuItems("Statistics"), context: context)
        }
        CommandGroup(replacing: .windowSize) {
            MenuSection(
                items: menuCommands("Window") {
                    $0.id != "window.minimize" && $0.id != "window.zoom"
                }, context: context)
        }
        CommandGroup(replacing: .help) {
            MenuSection(items: menuCommands("Help") { _ in true }, context: context)
        }
    }

    private func menuCommands(
        _ menu: String,
        _ include: (AppCommand) -> Bool
    ) -> [AppCommand] {
        CommandRegistry.standard.menuItems(menu).filter(include)
    }
}

struct StatisticsToolbarMenu: View {
    let context: CommandContext

    var body: some View {
        Menu {
            MenuSection(items: CommandRegistry.standard.menuItems("Statistics"), context: context)
        } label: {
            Label(String(localized: "Statistics"), systemImage: "chart.bar")
                .labelStyle(.titleAndIcon)
        }
        .help(String(localized: "Summarize or compare numeric columns"))
    }
}

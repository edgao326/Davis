import AppKit
import DavisCore
import SwiftUI

/// Whether a command can run right now; a disabled command carries the reason
/// that tooltips and the palette show (UI §15).
public enum CommandAvailability: Equatable {
    case enabled
    case disabled(String)

    public var isEnabled: Bool {
        if case .enabled = self { return true }
        return false
    }
}

/// What a command needs to decide availability and to act: the project, the
/// window's workspace and, for window-level actions, the window itself.
public struct CommandContext {
    public let project: ProjectModel
    public let workspace: WorkspaceModel
    public let window: NSWindow?
    public var showPalette: () -> Void
    public var openShortcuts: () -> Void

    public init(
        project: ProjectModel, workspace: WorkspaceModel,
        window: NSWindow?, showPalette: @escaping () -> Void = {},
        openShortcuts: @escaping () -> Void = {}
    ) {
        self.project = project
        self.workspace = workspace
        self.window = window
        self.showPalette = showPalette
        self.openShortcuts = openShortcuts
    }

    public var state: ProjectState { project.state }

    /// The focused pane's active item.
    public var activeItem: NodeRef? { workspace.activeItem }

    /// The item the commands act on: sidebar selection, else the active tab.
    public var targetItem: NodeRef? { workspace.selection ?? workspace.activeItem }
}

/// One command, defined once for menus, toolbar, context menus and palette
/// (architecture §12).
public struct AppCommand {
    public let id: String
    public let title: String
    /// Menu path under the top-level menu, e.g. ["File", "New"].
    public let menuPath: [String]
    public let shortcut: KeyboardShortcut?
    /// Display text for palette/shortcuts window ("⌘T").
    public let shortcutText: String?
    public let symbol: String?
    /// Groups the item into a section; a separator is drawn between sections.
    public let section: Int
    /// The title used where the menu path is not visible (palette, context
    /// menus). Defaults to the leaf of `menuPath` prefixed by its parent
    /// submenu — "Normalize Columns", "New Table".
    public let displayTitle: String?
    /// Commands the menu bar does not list (context menus and the palette).
    public let unlisted: Bool
    /// False for commands that act without a focused project (New, Open).
    public let needsContext: Bool
    public let isEnabled: (CommandContext) -> CommandAvailability
    public let run: (CommandContext) -> Void

    public init(
        id: String, title: String, menuPath: [String],
        shortcut: KeyboardShortcut? = nil, shortcutText: String? = nil,
        symbol: String? = nil, section: Int = 0,
        displayTitle: String? = nil, unlisted: Bool = false,
        needsContext: Bool = true,
        isEnabled: @escaping (CommandContext) -> CommandAvailability,
        run: @escaping (CommandContext) -> Void
    ) {
        self.id = id
        self.title = title
        self.menuPath = menuPath
        self.shortcut = shortcut
        self.shortcutText = shortcutText
        self.symbol = symbol
        self.section = section
        self.displayTitle = displayTitle
        self.unlisted = unlisted
        self.needsContext = needsContext
        self.isEnabled = isEnabled
        self.run = run
    }

    public var topMenu: String { menuPath.first ?? "" }
    /// Submenu path under the top menu, e.g. "New" in File ▸ New ▸ Table.
    public var submenus: [String] { Array(menuPath.dropFirst()) }

    /// The title shown in the palette: the explicit `displayTitle`, else the
    /// leaf disambiguated by its parent submenu ("Normalize Columns").
    public var paletteTitle: String {
        if let displayTitle { return displayTitle }
        if let parent = submenus.last { return "\(parent) \(title)" }
        return title
    }
}

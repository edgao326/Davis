import AppKit
import DavisCore

/// Matrix grid context menus: row, column and cell editing built from the
/// command registry, like the table menus (UI §7).
extension MatrixGridAdapter {
    public func grid(_ g: GridContainerView, menuFor target: GridMenuTarget) -> NSMenu? {
        workspace.matrixSelection = g.selection
        let ids: [String?]
        switch target {
        case .header:
            ids = ["matrix.insertColumns", "matrix.deleteColumns", "matrix.clear"]
        case .gutter:
            ids = ["matrix.insertRows", "matrix.deleteRows", "matrix.clear"]
        case .cell:
            ids = [
                "edit.cut", "edit.copy", "edit.paste", nil, "matrix.clear", nil,
                "matrix.insertRows", "matrix.deleteRows", "matrix.insertColumns", "matrix.deleteColumns",
            ]
        case .addColumn, .corner:
            return nil
        }
        let menu = NSMenu()
        for id in ids {
            guard let id else {
                menu.addItem(.separator())
                continue
            }
            menu.addItem(Self.menuItem(id))
        }
        return menu
    }

    private static func menuItem(_ id: String) -> NSMenuItem {
        let registry = CommandRegistry.standard
        let item = NSMenuItem(
            title: registry.command(id)?.title ?? id,
            action: #selector(MenuAction.run(_:)), keyEquivalent: "")
        item.representedObject = MenuAction(id: id)
        item.target = item.representedObject as? MenuAction
        if let context = CommandRunner.contextProvider(), let command = registry.command(id) {
            item.isEnabled = command.isEnabled(context).isEnabled
        }
        return item
    }
}

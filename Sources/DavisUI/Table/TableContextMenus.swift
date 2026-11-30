import AppKit
import DavisCore
import Foundation

/// The header and cell context menus of UI §7, built from the command
/// registry so availability and titles stay in one place.
extension TableGridAdapter {
    public func grid(_ g: GridContainerView, menuFor target: GridMenuTarget) -> NSMenu? {
        switch target {
        case .header:
            return headerMenu()
        case .cell:
            return cellMenu()
        case .addColumn:
            let menu = NSMenu()
            menu.addItem(item("table.addColumn"))
            return menu
        case .gutter, .corner:
            return nil
        }
    }

    private func item(_ id: String, title: String? = nil) -> NSMenuItem {
        let registry = CommandRegistry.standard
        let item = NSMenuItem(
            title: title ?? registry.command(id)?.title ?? id,
            action: #selector(MenuAction.run(_:)),
            keyEquivalent: "")
        item.representedObject = MenuAction(id: id)
        item.target = item.representedObject as? MenuAction
        if let context = CommandRunner.contextProvider(),
            let command = registry.command(id)
        {
            item.isEnabled = command.isEnabled(context).isEnabled
        }
        return item
    }

    private func submenu(_ title: String, _ ids: [String]) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let menu = NSMenu()
        for id in ids { menu.addItem(item(id)) }
        parent.submenu = menu
        return parent
    }

    /// Role ▸, Type ▸, Insert Left/Right, Delete, Clear, Sort ▸, Normalize,
    /// Fill ▸, Statistics (UI §7 header menu; Plot arrives in Part 3).
    private func headerMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(
            submenu(
                String(localized: "Role"),
                [
                    "table.role.x", "table.role.y", "table.role.z",
                    "table.role.xErr", "table.role.yErr", "table.role.label",
                    "table.role.none",
                ]))
        menu.addItem(
            submenu(
                String(localized: "Type"),
                ["table.type.numeric", "table.type.text", "table.type.date"]))
        let showComments = showsComments
        let commentRow = NSMenuItem(
            title: String(localized: "Show comment row"),
            action: #selector(CommentRowMenuAction.run(_:)), keyEquivalent: "")
        let toggle = CommentRowMenuAction { [weak self] in
            guard let self else { return }
            _ = self.project.perform(String(localized: "Show comment row")) { state in
                try state.setTableShowsComments(table: self.tableID, show: !showComments)
            }
        }
        commentRow.state = showComments ? .on : .off
        commentRow.representedObject = toggle
        commentRow.target = toggle
        menu.addItem(commentRow)
        menu.addItem(.separator())
        menu.addItem(item("table.insertColumnLeft"))
        menu.addItem(item("table.insertColumnRight"))
        menu.addItem(item("table.deleteColumns"))
        menu.addItem(item("table.clear"))
        menu.addItem(.separator())
        menu.addItem(item("table.sortColumns", title: String(localized: "Sort…")))
        menu.addItem(
            submenu(
                String(localized: "Normalize"),
                ["table.normalizeColumns", "table.normalizeSelection"]))
        menu.addItem(
            submenu(
                String(localized: "Fill"),
                ["table.fillRowNumbers", "table.fillRandom"]))
        menu.addItem(.separator())
        menu.addItem(
            submenu(
                String(localized: "Quick Fit"),
                [
                    "analysis.quickFit.linear", "analysis.quickFit.poly",
                    "analysis.quickFit.expDecay", "analysis.quickFit.expDecay2",
                    "analysis.quickFit.expDecay3", "analysis.quickFit.expGrowth",
                    "analysis.quickFit.boltzmann", "analysis.quickFit.gauss",
                    "analysis.quickFit.gaussAmp", "analysis.quickFit.lorentz",
                ]))
        menu.addItem(item("analysis.fit.wizard"))
        menu.addItem(.separator())
        menu.addItem(
            submenu(
                String(localized: "Statistics"),
                ["table.statisticsColumns", "table.statisticsRows", "analysis.frequencyCount"]))
        menu.addItem(
            submenu(
                String(localized: "Signal"),
                [
                    "analysis.correlate", "analysis.autocorrelate",
                    "analysis.convolve", "analysis.deconvolve",
                ]))
        return menu
    }

    /// Cut, Copy, Paste, Paste Transposed, Clear, Mask, Unmask, Insert Row
    /// Above/Below, Delete Rows, Fill ▸ (UI §7 cell menu).
    private func cellMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(item("edit.cut"))
        menu.addItem(item("edit.copy"))
        menu.addItem(item("edit.paste"))
        menu.addItem(item("edit.pasteTransposed"))
        menu.addItem(.separator())
        menu.addItem(item("table.clear"))
        menu.addItem(item("table.mask"))
        menu.addItem(item("table.unmask"))
        menu.addItem(.separator())
        menu.addItem(item("table.insertRowAbove"))
        menu.addItem(item("table.insertRowBelow"))
        menu.addItem(item("table.deleteRows"))
        menu.addItem(.separator())
        menu.addItem(
            submenu(
                String(localized: "Fill"),
                ["table.fillRowNumbers", "table.fillRandom"]))
        return menu
    }
}

/// One menu item → command hop (`NSMenuItem` needs an NSObject target).
final class MenuAction: NSObject {
    private let perform: () -> Bool

    init(id: String, perform: (() -> Bool)? = nil) {
        self.perform = perform ?? { CommandRunner.run(id) }
    }

    @objc func run(_ sender: NSMenuItem) {
        _ = perform()
    }
}

private final class CommentRowMenuAction: NSObject {
    let toggle: () -> Void

    init(_ toggle: @escaping () -> Void) { self.toggle = toggle }

    @objc func run(_ sender: NSMenuItem) { toggle() }
}

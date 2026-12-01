import AppKit
import DavisCore

extension CommandDefinitions {
    static var preparationFunctionBarTasks: [FunctionBarTask] {
        [.init(.data, "edit.pastePreview"), .init(.data, "table.prepare")]
    }

    static func preparationCommands(
        into registry: CommandRegistry, clipboard: PastePreviewClipboard = .shared
    ) {
        let needsText = String(localized: "Copy spreadsheet cells or delimited text first.")
        registry.register(AppCommand(
            id: "edit.pastePreview", title: String(localized: "Paste with Preview…"),
            menuPath: ["Edit"], symbol: "clipboard", section: 1,
            isEnabled: { _ in
                clipboard.hasText ? .enabled : .disabled(needsText)
            },
            run: { context in
                guard let text = clipboard.readText() else {
                    clipboard.refresh()
                    context.workspace.hint = needsText
                    return
                }
                context.workspace.importModel = ImportPreviewModel(
                    clipboardText: text, targetTableID: activeTable(context))
            }))
        registry.register(AppCommand(
            id: "table.prepare", title: String(localized: "Prepare Data…"),
            menuPath: ["Table"], symbol: "line.3.horizontal.decrease.circle",
            isEnabled: { context in
                guard activeTable(context) != nil else { return needsTable }
                return preparationSelection(context) == nil ? needsCells("prepare") : .enabled
            },
            run: { context in
                guard let selection = preparationSelection(context) else { return }
                context.workspace.sheetRequest = .prepare(selection)
            }))
    }

    private static func preparationSelection(_ context: CommandContext) -> TablePreparationSelection? {
        guard let id = activeTable(context), let table = context.state.tables[id],
            let selection = context.workspace.tableSelection
        else { return nil }
        return TablePreparationSelection(table: table, selection: selection)
    }
}

@Observable
final class PastePreviewClipboard {
    static let shared = PastePreviewClipboard(pasteboard: .general)
    private let pasteboard: NSPasteboard
    @ObservationIgnored private var changeCount: Int?
    @ObservationIgnored private var timer: Timer?
    private(set) var hasText = false

    init(pasteboard: NSPasteboard) {
        self.pasteboard = pasteboard
        refresh()
    }

    func startMonitoring() {
        refresh()
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            if NSApp?.isActive == true { self?.refresh() }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func refresh() {
        let nextCount = pasteboard.changeCount
        guard nextCount != changeCount else { return }
        changeCount = nextCount
        let available = readText() != nil
        if available != hasText { hasText = available }
    }

    func readText() -> String? {
        guard let text = pasteboard.string(forType: .string),
            !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return nil }
        return text
    }
}

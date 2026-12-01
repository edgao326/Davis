import AppKit
import DavisCore

extension CommandDefinitions {
    static func preparationCommands(into registry: CommandRegistry) {
        registry.register(AppCommand(
            id: "edit.pastePreview", title: String(localized: "Paste with Preview…"),
            menuPath: ["Edit"], symbol: "clipboard", section: 1,
            isEnabled: { _ in
                clipboardText() == nil
                    ? .disabled(String(localized: "Copy spreadsheet cells or delimited text first."))
                    : .enabled
            },
            run: { context in
                guard let text = clipboardText() else { return }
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

    private static func clipboardText() -> String? {
        guard let text = NSPasteboard.general.string(forType: .string),
            !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return nil }
        return text
    }

    private static func preparationSelection(_ context: CommandContext) -> TablePreparationSelection? {
        guard let id = activeTable(context), let table = context.state.tables[id],
            let selection = context.workspace.tableSelection
        else { return nil }
        return TablePreparationSelection(table: table, selection: selection)
    }
}

import AppKit
import DavisCore
import DavisIO

/// Shared actions behind the File commands: text import (open panel +
/// `TextImporter`) and table/results export (save panel + `TextExporter`).
public enum CommandHelpers {
    /// Imports a delimited text file as a new table in the focused project.
    public static func importData(_ ctx: CommandContext) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.title = String(localized: "Import Data")
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            guard let data = try? Data(contentsOf: url) else { continue }
            let options = TextImporter.detect(data)
            guard
                let imported = try? TextImporter.read(
                    data, options: options)
            else { continue }
            let base = url.deletingPathExtension().lastPathComponent
            var newID = UUID()
            _ = ctx.project.perform(String(localized: "Import Data")) { state in
                let id = try state.addTable(
                    name: base, rows: imported.rowCount,
                    columns: imported.columns.count)
                var table = state.tables[id]!
                table.columns = imported.columns.map { $0.column }
                state.tables[id] = table
                newID = id
            }
            ctx.workspace.open(.table(newID), state: ctx.state)
        }
    }

    public enum ExportFormat {
        case csv, latex
    }

    /// Exports the active table through a save panel.
    public static func export(_ ctx: CommandContext, format: ExportFormat) {
        guard case .table(let id)? = ctx.activeItem,
            let table = ctx.state.tables[id]
        else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue =
            table.name
            + (format == .csv ? ".csv" : ".tex")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let text =
            format == .csv
            ? TextExporter.csv(table)
            : LatexTable.export(table)
        try? text.write(to: url, atomically: true, encoding: .utf8)
    }

    /// Writes the result cards as plain text through a save panel.
    public static func exportResults(_ ctx: CommandContext) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Results.txt"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        var lines: [String] = []
        for card in ctx.state.results {
            lines.append(card.title)
            for parameter in card.result.parameters {
                let error =
                    parameter.error.isNaN
                    ? "" : " ± \(parameter.error)"
                lines.append("\(parameter.name) = \(parameter.value)\(error)")
            }
            if !card.result.message.isEmpty {
                lines.append(card.result.message)
            }
            lines.append("")
        }
        try? lines.joined(separator: "\n")
            .write(to: url, atomically: true, encoding: .utf8)
    }
}

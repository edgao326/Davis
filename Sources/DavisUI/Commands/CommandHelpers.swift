import AppKit
import DavisCore
import DavisIO

/// Shared actions behind the File commands: text import (open panel +
/// `ImportSheet`) and table/results export (save panel + `TextExporter`).
public enum CommandHelpers {
    /// Opens a file panel and presents `ImportSheet` for the chosen files.
    public static func importData(_ ctx: CommandContext) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.title = String(localized: "Import Data")
        guard panel.runModal() == .OK else { return }
        presentImport(urls: panel.urls, workspace: ctx.workspace)
    }

    /// Loads `urls` and opens `ImportSheet` on `workspace`.
    public static func presentImport(urls: [URL], workspace: WorkspaceModel) {
        let files: [ImportFile] = urls.compactMap { url in
            guard let data = try? Data(contentsOf: url) else { return nil }
            let base = url.deletingPathExtension().lastPathComponent
            return ImportFile(name: base, data: data)
        }
        guard !files.isEmpty else { return }
        let hasTarget: Bool
        if case .table = workspace.activeItem {
            hasTarget = true
        } else {
            hasTarget = false
        }
        workspace.importModel = ImportPreviewModel(
            files: files, hasTargetTable: hasTarget)
    }

    /// Loads dropped `NSItemProvider` file URLs and opens `ImportSheet`.
    public static func handleDroppedFiles(
        _ providers: [NSItemProvider], workspace: WorkspaceModel
    ) -> Bool {
        let matching = providers.filter {
            $0.hasItemConformingToTypeIdentifier("public.file-url")
        }
        guard !matching.isEmpty else { return false }
        let group = DispatchGroup()
        let lock = NSLock()
        var urls: [URL] = []
        for provider in matching {
            group.enter()
            provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { item, _ in
                defer { group.leave() }
                if let data = item as? Data,
                    let url = URL(dataRepresentation: data, relativeTo: nil)
                {
                    lock.lock()
                    urls.append(url)
                    lock.unlock()
                } else if let url = item as? URL {
                    lock.lock()
                    urls.append(url)
                    lock.unlock()
                }
            }
        }
        group.notify(queue: .main) {
            presentImport(urls: urls, workspace: workspace)
        }
        return true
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

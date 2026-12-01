import AppKit
import DavisCore
import DavisIO
import UniformTypeIdentifiers

/// Shared actions behind the File commands: unified open, text import (open panel +
/// `ImportSheet`) and table/results export (save panel + `TextExporter`).
public enum CommandHelpers {
    /// Allowed content types for File ▸ Open… — matches SciDAVis plus `.davis`.
    public static var openableContentTypes: [UTType] {
        var types: [UTType] = [
            .davisProject, .sciprjProject, .gzip,
            .commaSeparatedText, .tabSeparatedText, .plainText,
        ]
        if let dat = UTType(filenameExtension: "dat") { types.append(dat) }
        return types
    }

    /// Unified File ▸ Open… accepting `.davis`, `.sciprj`/`.sciprj.gz`, and tabular text files.
    public static func openAnyFile(workspace: WorkspaceModel?) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = openableContentTypes
        panel.allowsOtherFileTypes = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.title = String(localized: "Open")
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        routeOpenedURLs(panel.urls, workspace: workspace)
    }

    /// Routes opened or dropped file URLs to the matching Davis loader.
    public static func routeOpenedURLs(_ urls: [URL], workspace: WorkspaceModel?) {
        var textURLs: [URL] = []
        for url in urls {
            let lower = url.lastPathComponent.lowercased()
            if lower.hasSuffix(".davis") {
                NSDocumentController.shared.openDocument(
                    withContentsOf: url, display: true) { _, _, _ in }
            } else if lower.hasSuffix(".sciprj") || lower.hasSuffix(".sciprj.gz") {
                do {
                    _ = try SciprjReader.read(url: url)
                    LaunchCoordinator.shared.openLegacyProject(url)
                } catch {
                    let alert = NSAlert()
                    alert.messageText = String(localized: "Could Not Import Project")
                    alert.informativeText = error.localizedDescription
                    alert.runModal()
                }
            } else {
                textURLs.append(url)
            }
        }
        if !textURLs.isEmpty {
            if let workspace {
                presentImport(urls: textURLs, workspace: workspace)
            } else {
                LaunchCoordinator.shared.openImportData(urls: textURLs)
            }
        }
    }

    /// Opens a file panel and presents `ImageImportSheet` for the chosen image.
    public static func importImage(_ ctx: CommandContext) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff, .bmp, .gif, .heic, .webP]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = String(localized: "Import Image as Matrix")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            ctx.workspace.imageImportModel = try ImageImportModel(url: url)
        } catch {
            let alert = NSAlert()
            alert.messageText = String(localized: "Could Not Read Image")
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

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
        let target: UUID?
        if case .table(let id) = workspace.activeItem {
            target = id
        } else {
            target = nil
        }
        workspace.importModel = ImportPreviewModel(
            files: files, targetTableID: target)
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
            routeOpenedURLs(urls, workspace: workspace)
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
            if card.result.study != nil {
                lines.append(ResultFormatter.plainText(card))
                lines.append("")
                continue
            }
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

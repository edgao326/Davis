import AppKit
import DavisCore
import SwiftUI

enum NotebookActions {
    static func open(_ context: CommandContext) {
        let node = context.state.notebookNode
        context.workspace.open(node, in: context.workspace.paneHolding(node), state: context.state)
    }

    static func add(_ source: NotebookBlock.Source, context: CommandContext) {
        if context.state.notebook?.blocks.contains(where: { $0.content == .linked(source) }) != true {
            guard case .success = context.project.perform(String(localized: "Add to Notebook"), {
                try $0.addNotebookSource(source)
            }) else { return }
        }
        open(context)
    }

    static func currentSource(_ context: CommandContext) -> NotebookBlock.Source? {
        if case .figure(let id) = context.activeItem, context.state.figures[id] != nil { return .figure(id) }
        if context.workspace.inspectorVisible, context.workspace.inspectorTab == "Analysis",
            let draft = context.workspace.analysisDraft, !draft.isDirty, let id = draft.derivationID,
            let card = context.state.results.first(where: { $0.derivation == id })
        {
            return .result(card.id)
        }
        return nil
    }

    static func sourceAction(_ source: NotebookBlock.Source, context: CommandContext) -> (() -> Void)? {
        switch source {
        case .figure(let id):
            guard context.state.figures[id] != nil else { return nil }
            return { context.workspace.open(.figure(id), state: context.state) }
        case .result(let id):
            guard let derivation = context.state.results.first(where: { $0.id == id })?.derivation,
                context.state.derivations[derivation] != nil
            else { return nil }
            return { context.workspace.requestAnalysisResult(derivation, project: context.project) }
        }
    }

    static func inputAction(_ source: NotebookBlock.Source, context: CommandContext) -> (() -> Void)? {
        guard case .result(let id) = source,
            let card = context.state.results.first(where: { $0.id == id }),
            let spec = card.result.provenance?.settings ?? card.derivation.flatMap({ context.state.derivations[$0]?.spec }),
            let input = AnalysisInputReference(spec: spec), context.state.tables[input.table] != nil
        else { return nil }
        return {
            context.workspace.openAnalysisSource(AnalysisDraft(name: card.title, spec: spec), project: context.project)
        }
    }

    @MainActor
    static func export(_ context: CommandContext) {
        do {
            let packet = try NotebookReport.packet(from: context.state)
            let panel = NSSavePanel()
            panel.title = String(localized: "Export Notebook")
            panel.message = String(localized: "Choose a new folder name for the Markdown report and its figures.")
            panel.nameFieldStringValue = String(localized: "Notebook Report")
            panel.prompt = String(localized: "Export")
            guard panel.runModal() == .OK, let url = panel.url else { return }
            try packet.write(to: url)
            NSWorkspace.shared.activateFileViewerSelecting([url.appendingPathComponent("Report.md")])
        } catch {
            context.workspace.notebookMessage = error.localizedDescription
            open(context)
        }
    }
}

extension CommandDefinitions {
    static var notebookFunctionBarTasks: [FunctionBarTask] {
        [
            FunctionBarTask(.report, "view.notebook"),
            FunctionBarTask(.report, "report.addToNotebook"),
            FunctionBarTask(.report, "file.exportNotebook", String(localized: "Export Notebook…")),
        ]
    }

    static func notebookCommands(into registry: CommandRegistry) {
        registry.register(AppCommand(
            id: "view.notebook", title: String(localized: "Open Notebook"), menuPath: ["View"],
            symbol: "book.closed", isEnabled: { _ in .enabled }, run: NotebookActions.open))
        registry.register(AppCommand(
            id: "report.addToNotebook", title: String(localized: "Add to Notebook"), menuPath: ["Edit"],
            isEnabled: { context in
                NotebookActions.currentSource(context) != nil
                    ? .enabled : .disabled(String(localized: "Open a figure or a committed analysis result."))
            }, run: { context in
                if let source = NotebookActions.currentSource(context) {
                    NotebookActions.add(source, context: context)
                }
            }))
        registry.register(AppCommand(
            id: "file.exportNotebook", title: String(localized: "Notebook…"), menuPath: ["File", "Export"],
            isEnabled: { context in
                context.state.notebook?.blocks.isEmpty == false
                    ? .enabled : .disabled(String(localized: "Add a block to the Notebook first."))
            }, run: { context in
                MainActor.assumeIsolated { NotebookActions.export(context) }
            }))
    }
}

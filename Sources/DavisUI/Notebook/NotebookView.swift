import DavisCore
import SwiftUI

struct NotebookView: View {
    let project: ProjectModel
    let workspace: WorkspaceModel

    private var context: CommandContext {
        CommandContext(project: project, workspace: workspace, window: nil)
    }

    var body: some View {
        let _ = project.revision
        let notebook = project.state.notebook ?? Notebook()
        ScrollView {
            LazyVStack(alignment: .leading, spacing: DS.Space.l) {
                TextField(String(localized: "Report title"), text: Binding(
                    get: { project.state.notebook?.title ?? "" },
                    set: { title in edit("Edit Report Title", coalesce: "notebook-title") { $0.setNotebookTitle(title) } }
                ))
                .font(DS.Fonts.welcomeTitle)
                .textFieldStyle(.plain)
                HStack {
                    Menu(String(localized: "Add Prose")) {
                        proseButton(String(localized: "Method Notes"))
                        proseButton(String(localized: "Interpretation"))
                        proseButton(String(localized: "Notes"))
                    }
                    Spacer()
                    Button(String(localized: "Export Notebook…")) {
                        CommandRegistry.run("file.exportNotebook", registry: .standard, context: context)
                    }
                    .disabled(notebook.blocks.isEmpty)
                    .help(notebook.blocks.isEmpty
                        ? String(localized: "Add a block to the Notebook first.")
                        : String(localized: "Export Markdown and figure assets"))
                }
                if let message = workspace.notebookMessage {
                    HStack(alignment: .top) {
                        Text(message).textSelection(.enabled)
                        Spacer()
                        Button(String(localized: "Dismiss")) { workspace.notebookMessage = nil }
                    }
                    .foregroundStyle(DS.secondaryLabel)
                }
                if notebook.blocks.isEmpty {
                    Text(String(localized: "Write your method and interpretation here. Use Report to add a figure, or add a result from the Analysis inspector or Results history."))
                        .foregroundStyle(DS.secondaryLabel)
                }
                ForEach(Array(notebook.blocks.enumerated()), id: \.element.id) { index, block in
                    Divider()
                    blockView(block, index: index, count: notebook.blocks.count)
                }
            }
            .font(DS.Fonts.body)
            .frame(maxWidth: DS.Size.readingColumn, alignment: .leading)
            .padding(DS.Space.xl)
            .frame(maxWidth: .infinity)
        }
    }

    private func proseButton(_ title: String) -> some View {
        Button(title) { edit("Add Prose") { $0.addNotebookProse(title: title) } }
    }

    private func blockView(_ block: NotebookBlock, index: Int, count: Int) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.s) {
            HStack {
                Text(blockTitle(block)).font(DS.Fonts.bodySemibold).accessibilityAddTraits(.isHeader)
                Spacer()
                icon("arrow.up", String(localized: "Move block up"), disabled: index == 0) {
                    edit("Move Notebook Block") { try $0.moveNotebookBlock(block.id, to: index - 1) }
                }
                icon("arrow.down", String(localized: "Move block down"), disabled: index + 1 == count) {
                    edit("Move Notebook Block") { try $0.moveNotebookBlock(block.id, to: index + 1) }
                }
                icon("trash", String(localized: "Remove block")) {
                    edit("Remove Notebook Block") { try $0.removeNotebookBlock(block.id) }
                }
            }
            switch block.content {
            case .prose(let text):
                TextField(block.title, text: proseBinding(for: block.id, fallback: text), axis: .vertical)
                .lineLimit(3...)
            case .linked(let source):
                let status = project.state.notebookStatus(for: source)
                linkedHeader(source, status: status) {
                    if status.canCapture {
                        Button(String(localized: "Freeze")) { freeze(block.id, source: source) }
                            .help(String(localized: "Keep these values or this figure as a fixed snapshot"))
                    }
                }
                if case .result(let id) = source,
                    let card = project.state.results.first(where: { $0.id == id })
                {
                    Text(NotebookReport.resultSummary(card, in: project.state)).font(DS.Fonts.data)
                        .textSelection(.enabled)
                } else if status.canCapture, case .figure(let id) = source,
                    let figure = project.state.figures[id]
                {
                    figurePreview(NotebookReport.figurePNG(figure, in: project.state, dpi: 144), title: figure.name)
                }
            case .frozen(let source, let snapshot):
                linkedHeader(source, status: .frozen) { EmptyView() }
                switch snapshot {
                case .result(let summary, _):
                    Text(summary).font(DS.Fonts.data).textSelection(.enabled)
                case .figure(let png):
                    figurePreview(png, title: block.title)
                }
            }
        }
    }

    func proseBinding(for id: UUID, fallback: String) -> Binding<String> {
        func currentText() -> String? {
            guard case .prose(let text)? = project.state.notebook?.blocks.first(where: { $0.id == id })?.content
            else { return nil }
            return text
        }
        return Binding(
            get: { currentText() ?? fallback },
            set: { value in
                guard currentText() != nil else { return }
                edit("Edit Notebook Prose", coalesce: "notebook-\(id)") {
                    try $0.setNotebookProse(id, text: value)
                }
            }
        )
    }

    @ViewBuilder private func figurePreview(_ png: Data, title: String) -> some View {
        if let image = NSImage(data: png) {
            Image(nsImage: image).resizable().scaledToFit()
                .frame(maxHeight: DS.Size.notebookFigurePreviewHeight, alignment: .leading)
                .accessibilityLabel(title)
        }
    }

    private func blockTitle(_ block: NotebookBlock) -> String {
        if case .linked(let source) = block.content {
            return project.state.notebookTitle(for: source) ?? block.title
        }
        return block.title
    }

    private func linkedHeader<Actions: View>(
        _ source: NotebookBlock.Source, status: NotebookLinkStatus, @ViewBuilder actions: () -> Actions
    ) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack { linkStatus(status); sourceButton(source); actions() }
            VStack(alignment: .leading, spacing: DS.Space.s) {
                linkStatus(status)
                HStack { sourceButton(source); actions() }
            }
        }
    }

    private func linkStatus(_ status: NotebookLinkStatus) -> some View {
        Text(status.label).foregroundStyle(DS.secondaryLabel)
    }

    @ViewBuilder private func sourceButton(_ source: NotebookBlock.Source) -> some View {
        if let action = NotebookActions.inputAction(source, context: context) {
            Button(String(localized: "Go to Data"), action: action)
        }
        if let action = NotebookActions.sourceAction(source, context: context) {
            switch source {
            case .figure: Button(String(localized: "Open Figure"), action: action)
            case .result: Button(String(localized: "Open Analysis"), action: action)
            }
        }
    }

    private func icon(_ symbol: String, _ title: String, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: symbol).labelStyle(.iconOnly) }
            .buttonStyle(.borderless)
            .help(title)
            .accessibilityLabel(title)
            .disabled(disabled)
    }

    private func freeze(_ id: UUID, source: NotebookBlock.Source) {
        do {
            let snapshot = try NotebookReport.capture(source, in: project.state)
            edit("Freeze Notebook Block") { try $0.freezeNotebookBlock(id, snapshot: snapshot) }
        } catch {
            workspace.notebookMessage = error.localizedDescription
        }
    }

    private func edit(_ title: String, coalesce: String? = nil, _ change: (inout ProjectState) throws -> Void) {
        workspace.notebookMessage = nil
        if case .failure(let error) = project.perform(title, coalesce: coalesce, change) {
            workspace.notebookMessage = error.message
        }
    }
}

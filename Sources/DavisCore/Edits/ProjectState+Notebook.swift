import Foundation

extension ProjectState {
    public mutating func setNotebookTitle(_ title: String) {
        updateNotebook { $0.title = title }
    }

    public mutating func addNotebookProse(title: String, text: String = "") {
        updateNotebook { $0.blocks.append(NotebookBlock(title: title, content: .prose(text))) }
    }

    public mutating func addNotebookSource(_ source: NotebookBlock.Source) throws {
        guard let title = notebookTitle(for: source) else { throw EditError("The source was removed.") }
        updateNotebook { notebook in
            guard !notebook.blocks.contains(where: { $0.content == .linked(source) }) else { return }
            notebook.blocks.append(NotebookBlock(title: title, content: .linked(source)))
        }
    }

    public mutating func setNotebookProse(_ id: UUID, text: String) throws {
        let index = try notebookIndex(id)
        guard case .prose = notebook?.blocks[index].content else { throw EditError("This block is not prose.") }
        notebook?.blocks[index].content = .prose(text)
    }

    public mutating func moveNotebookBlock(_ id: UUID, to destination: Int) throws {
        let index = try notebookIndex(id)
        guard var notebook, notebook.blocks.indices.contains(destination) else {
            throw EditError("That block position does not exist.")
        }
        let block = notebook.blocks.remove(at: index)
        notebook.blocks.insert(block, at: destination)
        self.notebook = notebook
    }

    public mutating func removeNotebookBlock(_ id: UUID) throws {
        let index = try notebookIndex(id)
        notebook?.blocks.remove(at: index)
    }

    public mutating func freezeNotebookBlock(_ id: UUID, snapshot: NotebookBlock.Snapshot) throws {
        let index = try notebookIndex(id)
        guard case .linked(let source) = notebook?.blocks[index].content,
            notebookStatus(for: source).canCapture
        else { throw EditError("Refresh or restore the source before freezing this block.") }
        switch (source, snapshot) {
        case (.result, .result), (.figure, .figure): break
        default: throw EditError("The snapshot does not match this block.")
        }
        if let title = notebookTitle(for: source) { notebook?.blocks[index].title = title }
        notebook?.blocks[index].content = .frozen(source, snapshot)
    }

    private mutating func updateNotebook(_ change: (inout Notebook) -> Void) {
        var value = notebook ?? Notebook()
        change(&value)
        notebook = value
    }

    private func notebookIndex(_ id: UUID) throws -> Int {
        guard let index = notebook?.blocks.firstIndex(where: { $0.id == id }) else {
            throw EditError("That notebook block does not exist.")
        }
        return index
    }
}

import Foundation

extension ProjectState {
    private func checkedFolder(_ id: UUID) throws -> Folder {
        guard let folder = folders[id] else { throw EditError("That folder does not exist.") }
        return folder
    }

    public func itemName(_ node: NodeRef) -> String? {
        switch node {
        case .folder(let id): return folders[id]?.name
        case .table(let id): return tables[id]?.name
        case .matrix(let id): return matrices[id]?.name
        case .figure(let id): return figures[id]?.name
        case .note(let id): return notes[id]?.name
        case .notebook(let id): return id == rootFolder ? "Notebook" : nil
        }
    }

    private func allNames() -> Set<String> {
        Set(
            folders.values.map { $0.name }
                + tables.values.map { $0.name }
                + matrices.values.map { $0.name }
                + figures.values.map { $0.name }
                + notes.values.map { $0.name })
    }

    public mutating func uniqueName(_ base: String) -> String {
        Naming.unique(base, existing: allNames())
    }

    public mutating func appendTableNode(_ id: UUID) {
        try? append(.table(id), to: rootFolder)
    }

    private mutating func append(
        _ node: NodeRef, to folderID: UUID,
        at index: Int? = nil
    ) throws {
        guard var folder = folders[folderID] else {
            throw EditError("That folder does not exist.")
        }
        let at = min(index ?? folder.children.count, folder.children.count)
        folder.children.insert(node, at: at)
        folders[folderID] = folder
    }

    @discardableResult
    public mutating func addFolder(name: String, in parent: UUID? = nil) throws -> UUID {
        let parentID = parent ?? rootFolder
        _ = try checkedFolder(parentID)
        let folder = Folder(id: UUID(), name: uniqueName(name))
        folders[folder.id] = folder
        try append(.folder(folder.id), to: parentID)
        return folder.id
    }

    @discardableResult
    public mutating func addTable(
        name: String,
        rows: Int = CoreDefaults.current.defaultTableRows,
        columns columnCount: Int = CoreDefaults.current.defaultTableColumns,
        in parent: UUID? = nil
    ) throws -> UUID {
        guard rows >= 0, columnCount >= 0 else {
            throw EditError("The table size cannot be negative.")
        }
        let parentID = parent ?? rootFolder
        _ = try checkedFolder(parentID)
        let id = UUID()
        let format = CoreDefaults.current.defaultNumberFormat
        var columns: [Column] = []
        for index in 0..<columnCount {
            columns.append(
                Column(
                    id: UUID(), name: Naming.columnName(at: index),
                    role: index == 0 ? .x : .y,
                    values: .number([Double](repeating: .nan, count: rows)),
                    format: format))
        }
        tables[id] = Table(id: id, name: uniqueName(name), columns: columns, rowCount: rows)
        try append(.table(id), to: parentID)
        return id
    }

    @discardableResult
    public mutating func addMatrix(
        name: String, rows: Int = 10, columns: Int = 10,
        in parent: UUID? = nil
    ) throws -> UUID {
        guard rows > 0, columns > 0 else {
            throw EditError("A matrix needs at least one row and one column.")
        }
        guard Matrix.cellCount(rows: rows, columns: columns) != nil else {
            throw EditError("The matrix dimensions are too large.")
        }
        let parentID = parent ?? rootFolder
        _ = try checkedFolder(parentID)
        let id = UUID()
        matrices[id] = Matrix(id: id, name: uniqueName(name), rows: rows, columns: columns)
        try append(.matrix(id), to: parentID)
        return id
    }

    @discardableResult
    public mutating func addFigure(name: String, in parent: UUID? = nil) throws -> UUID {
        let parentID = parent ?? rootFolder
        _ = try checkedFolder(parentID)
        let id = UUID()
        figures[id] = Figure(id: id, name: uniqueName(name), theme: .modern)
        try append(.figure(id), to: parentID)
        return id
    }

    @discardableResult
    public mutating func addNote(
        name: String, kind: NoteKind = .text,
        in parent: UUID? = nil
    ) throws -> UUID {
        let parentID = parent ?? rootFolder
        _ = try checkedFolder(parentID)
        let id = UUID()
        notes[id] = Note(id: id, name: uniqueName(name), kind: kind)
        try append(.note(id), to: parentID)
        return id
    }

    public mutating func setNoteText(note id: UUID, text: String) throws {
        guard var note = notes[id] else { throw EditError("That note does not exist.") }
        note.text = text
        notes[id] = note
    }

    public mutating func deleteResult(id: UUID) throws {
        guard results.contains(where: { $0.id == id }) else {
            throw EditError("That result does not exist.")
        }
        results.removeAll { $0.id == id }
    }

    public mutating func rename(_ node: NodeRef, to name: String) throws {
        guard itemName(node) != nil else { throw EditError("That item does not exist.") }
        var names = allNames()
        if let old = itemName(node) { names.remove(old) }
        let clean = Naming.unique(name, existing: names)
        switch node {
        case .folder(let id): folders[id]?.name = clean
        case .table(let id): tables[id]?.name = clean
        case .matrix(let id): matrices[id]?.name = clean
        case .figure(let id): figures[id]?.name = clean
        case .note(let id): notes[id]?.name = clean
        case .notebook: throw EditError("Rename the report title in the Notebook.")
        }
    }

    private mutating func removeReference(_ node: NodeRef) {
        for id in folders.keys {
            folders[id]?.children.removeAll { $0 == node }
        }
    }

    public func parent(of node: NodeRef) -> UUID? {
        folders.values.first { $0.children.contains(node) }?.id
    }

    public mutating func move(_ node: NodeRef, to folder: UUID, at index: Int? = nil) throws {
        if case .notebook = node { throw EditError("The Notebook cannot be moved.") }
        guard itemName(node) != nil else { throw EditError("That item does not exist.") }
        _ = try checkedFolder(folder)
        if case .folder(let id) = node, id == rootFolder {
            throw EditError("The project folder cannot be moved.")
        }
        removeReference(node)
        try append(node, to: folder, at: index)
    }

    public mutating func delete(_ node: NodeRef) throws {
        if case .notebook = node { throw EditError("Remove individual blocks in the Notebook.") }
        guard itemName(node) != nil else { throw EditError("That item does not exist.") }
        if case .folder(let id) = node, id == rootFolder {
            throw EditError("The project folder cannot be deleted.")
        }
        removeReference(node)
        switch node {
        case .folder(let id):
            if let children = folders[id]?.children {
                for child in children { try? delete(child) }
            }
            folders.removeValue(forKey: id)
        case .table(let id):
            tables.removeValue(forKey: id)
        case .matrix(let id):
            matrices.removeValue(forKey: id)
        case .figure(let id):
            figures.removeValue(forKey: id)
        case .note(let id):
            notes.removeValue(forKey: id)
        case .notebook: break
        }
    }

    @discardableResult
    public mutating func duplicate(_ node: NodeRef) throws -> NodeRef {
        guard itemName(node) != nil, let parent = parent(of: node) else {
            throw EditError("That item does not exist.")
        }
        switch node {
        case .folder(let id):
            guard let value = folders[id] else { throw EditError("That item does not exist.") }
            var copy = value
            copy.id = UUID()
            copy.name = uniqueName(value.name)
            copy.children = []
            folders[copy.id] = copy
            try append(.folder(copy.id), to: parent)
            for child in value.children {
                if let childCopy = try? duplicate(child), var folder = folders[copy.id] {
                    folder.children.append(childCopy)
                    folders[copy.id] = folder
                }
            }
            return .folder(copy.id)
        case .table(let id):
            guard var copy = tables[id] else { throw EditError("That item does not exist.") }
            copy.id = UUID()
            copy.name = uniqueName(copy.name)
            for i in copy.columns.indices { copy.columns[i].id = UUID() }
            tables[copy.id] = copy
            try append(.table(copy.id), to: parent)
            return .table(copy.id)
        case .matrix(let id):
            guard var copy = matrices[id] else { throw EditError("That item does not exist.") }
            copy.id = UUID()
            copy.name = uniqueName(copy.name)
            matrices[copy.id] = copy
            try append(.matrix(copy.id), to: parent)
            return .matrix(copy.id)
        case .figure(let id):
            guard var copy = figures[id] else { throw EditError("That item does not exist.") }
            copy.id = UUID()
            copy.name = uniqueName(copy.name)
            figures[copy.id] = copy
            try append(.figure(copy.id), to: parent)
            return .figure(copy.id)
        case .note(let id):
            guard var copy = notes[id] else { throw EditError("That item does not exist.") }
            copy.id = UUID()
            copy.name = uniqueName(copy.name)
            notes[copy.id] = copy
            try append(.note(copy.id), to: parent)
            return .note(copy.id)
        case .notebook: throw EditError("Each project has one Notebook.")
        }
    }

    /// Figures and derivation output tables that read the item.
    public func dependents(of node: NodeRef) -> [NodeRef] {
        var result: [NodeRef] = []
        for figure in figures.values {
            let uses = figure.layers.flatMap { $0.series }.contains { series in
                switch series.source {
                case .columns(let table, _, _, _, _, _): return node == .table(table)
                case .matrix(let matrix): return node == .matrix(matrix)
                case .function: return false
                }
            }
            let diagnosticTable = figure.diagnosticSource?.request.sourceTable(in: self)
            if uses || figure.plot3D?.source.dependency == node || diagnosticTable.map(NodeRef.table) == node {
                result.append(.figure(figure.id))
            }
        }
        for derivation in derivations.values {
            if let id = derivation.output.tableID, node == .table(id) {
                result.append(.table(id))
            }
        }
        return result
    }
}

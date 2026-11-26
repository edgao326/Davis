import Foundation

public struct ProjectState: Codable, Equatable {
    public var formatVersion = 1
    public var rootFolder: UUID
    public var folders: [UUID: Folder] = [:]
    public var tables: [UUID: Table] = [:]
    public var matrices: [UUID: Matrix] = [:]
    public var figures: [UUID: Figure] = [:]
    public var notes: [UUID: Note] = [:]
    public var derivations: [UUID: Derivation] = [:]
    public var results: [ResultCard] = []
    public var themes: [FigureTheme] = []

    public init() {
        let root = Folder(id: UUID(), name: "Project", children: [])
        rootFolder = root.id
        folders[root.id] = root
    }
}

public struct Folder: Codable, Equatable {
    public var id: UUID
    public var name: String
    public var children: [NodeRef]

    public init(id: UUID, name: String, children: [NodeRef] = []) {
        self.id = id
        self.name = name
        self.children = children
    }
}

public enum NodeRef: Hashable, Codable {
    case folder(UUID)
    case table(UUID)
    case matrix(UUID)
    case figure(UUID)
    case note(UUID)

    public var id: UUID {
        switch self {
        case .folder(let id), .table(let id), .matrix(let id),
            .figure(let id), .note(let id):
            return id
        }
    }
}

/// Open tabs, panel and sidebar state — saved with the project, not undoable.
public struct WorkspaceState: Codable, Equatable {
    public var openTabs: [UUID] = []
    public var sidebarVisible = true
    public var inspectorVisible = true
    public var panelVisible = false
    public var expandedNodes: [UUID] = []

    public init() {}
}

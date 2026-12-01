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
    public var notebook: Notebook?

    public init() {
        let root = Folder(id: UUID(), name: "Project", children: [])
        rootFolder = root.id
        folders[root.id] = root
    }

    private enum CodingKeys: String, CodingKey {
        case formatVersion, rootFolder, folders, tables, matrices, figures, notes, derivations, results, themes, notebook
    }

    /// Encodes all `[UUID: T]` dictionaries sorted by UUID string so `project.json` is
    /// byte-deterministic while remaining 100% compatible with synthesized `init(from:)`.
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(formatVersion, forKey: .formatVersion)
        try c.encode(rootFolder, forKey: .rootFolder)
        try encodeSorted(folders, forKey: .folders, into: &c)
        try encodeSorted(tables, forKey: .tables, into: &c)
        try encodeSorted(matrices, forKey: .matrices, into: &c)
        try encodeSorted(figures, forKey: .figures, into: &c)
        try encodeSorted(notes, forKey: .notes, into: &c)
        try encodeSorted(derivations, forKey: .derivations, into: &c)
        try c.encode(results, forKey: .results)
        try c.encode(themes, forKey: .themes)
        try c.encodeIfPresent(notebook, forKey: .notebook)
    }

    private func encodeSorted<V: Encodable>(
        _ dict: [UUID: V], forKey key: CodingKeys,
        into container: inout KeyedEncodingContainer<CodingKeys>
    ) throws {
        var u = container.nestedUnkeyedContainer(forKey: key)
        for (k, v) in dict.sorted(by: { $0.key.uuidString < $1.key.uuidString }) {
            try u.encode(k)
            try u.encode(v)
        }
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
    case notebook(UUID)

    public var id: UUID {
        switch self {
        case .folder(let id), .table(let id), .matrix(let id),
            .figure(let id), .note(let id), .notebook(let id):
            return id
        }
    }
}

/// Open tabs, panel and sidebar state — saved with the project, not undoable.
public struct WorkspaceState: Codable, Equatable {
    /// One editor pane: its open tabs and the active one, in order.
    public struct Pane: Codable, Equatable {
        public var tabs: [NodeRef] = []
        public var activeTab: NodeRef?

        public init(tabs: [NodeRef] = [], activeTab: NodeRef? = nil) {
            self.tabs = tabs
            self.activeTab = activeTab
        }
    }

    /// One or two panes; the second exists only while the split is on.
    public var panes: [Pane] = [Pane()]
    public var focusedPane = 0
    public var splitVisible = false
    public var divider = 0.5
    public var sidebarVisible = true
    public var sidebarWidth: Double = 220
    public var inspectorVisible = true
    public var inspectorWidth: Double = 280
    public var inspectorTab = "Format"
    public var panelVisible = false
    public var panelHeight: Double = 180
    public var panelTab = "Results"
    public var expandedNodes: [UUID] = []

    public init() {}

    /// Defaults for every key so older files decode.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        panes = try c.decodeIfPresent([Pane].self, forKey: .panes) ?? [Pane()]
        focusedPane = try c.decodeIfPresent(Int.self, forKey: .focusedPane) ?? 0
        splitVisible = try c.decodeIfPresent(Bool.self, forKey: .splitVisible) ?? false
        divider = try c.decodeIfPresent(Double.self, forKey: .divider) ?? 0.5
        sidebarVisible = try c.decodeIfPresent(Bool.self, forKey: .sidebarVisible) ?? true
        sidebarWidth = try c.decodeIfPresent(Double.self, forKey: .sidebarWidth) ?? 220
        inspectorVisible = try c.decodeIfPresent(Bool.self, forKey: .inspectorVisible) ?? true
        inspectorWidth = try c.decodeIfPresent(Double.self, forKey: .inspectorWidth) ?? 280
        inspectorTab = try c.decodeIfPresent(String.self, forKey: .inspectorTab) ?? "Format"
        panelVisible = try c.decodeIfPresent(Bool.self, forKey: .panelVisible) ?? false
        panelHeight = try c.decodeIfPresent(Double.self, forKey: .panelHeight) ?? 180
        panelTab = try c.decodeIfPresent(String.self, forKey: .panelTab) ?? "Results"
        expandedNodes = try c.decodeIfPresent([UUID].self, forKey: .expandedNodes) ?? []
    }
}

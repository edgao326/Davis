import DavisCore
import SwiftUI
import UniformTypeIdentifiers

/// Which tree nodes the sidebar filter shows: a node is visible when its name
/// matches or it has a visible descendant (UI §5). Plain, testable logic.
public enum SidebarTree {
    public struct Row: Equatable {
        public var node: NodeRef
        public var depth: Int
        public var isFolder: Bool
        public var matching: Bool
    }

    /// Rows in display order given `expanded` folders and a `filter` query.
    public static func rows(
        state: ProjectState, expanded: Set<UUID>,
        filter: String
    ) -> [Row] {
        var rows: [Row] = []
        append(
            node: .folder(state.rootFolder), depth: 0, state: state,
            expanded: expanded, filter: filter, into: &rows)
        return rows
    }

    private static func matches(_ name: String?, _ filter: String) -> Bool {
        guard !filter.isEmpty, let name else { return !filter.isEmpty ? false : true }
        return name.range(of: filter, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }

    private static func matchesSubtree(
        _ node: NodeRef, state: ProjectState,
        filter: String
    ) -> Bool {
        if matches(state.itemName(node), filter) { return true }
        guard case .folder(let id) = node, let folder = state.folders[id] else { return false }
        return folder.children.contains { matchesSubtree($0, state: state, filter: filter) }
    }

    private static func append(
        node: NodeRef, depth: Int, state: ProjectState,
        expanded: Set<UUID>, filter: String, into rows: inout [Row]
    ) {
        let isFolder = node.isFolder
        if depth > 0 {
            guard filter.isEmpty || matchesSubtree(node, state: state, filter: filter) else {
                return
            }
            rows.append(
                Row(
                    node: node, depth: depth - 1, isFolder: isFolder,
                    matching: matches(state.itemName(node), filter)))
        }
        // The root folder is always expanded; other folders need an explicit
        // expansion or an active filter.
        guard isFolder, case .folder(let id) = node,
            let folder = state.folders[id]
        else { return }
        let isExpanded = id == state.rootFolder || expanded.contains(id)
        guard !filter.isEmpty || isExpanded else { return }
        for child in folder.children {
            append(
                node: child, depth: depth + 1, state: state,
                expanded: expanded, filter: filter, into: &rows)
        }
    }
}

extension NodeRef {
    public var isFolder: Bool {
        if case .folder = self { return true }
        return false
    }
}

/// The project tree with filter field, context menu and the `＋` footer (UI §5).
public struct SidebarView: View {
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel
    let onNew: () -> Void
    @State private var collapsedGroups: Set<SidebarGroup> = []

    public var body: some View {
        VStack(spacing: 0) {
            filterField
            ScrollView {
                LazyVStack(spacing: DS.Space.m) {
                    let groups = SidebarTree.groupedRows(
                        state: project.state,
                        expanded: workspace.expandedNodes,
                        filter: workspace.filter)
                    let showNotebook = workspace.filter.isEmpty
                        || String(localized: "Notebook").localizedCaseInsensitiveContains(workspace.filter)
                    if groups.allSatisfy({ $0.rows.isEmpty }) && !showNotebook {
                        Text(String(localized: "No items"))
                            .font(DS.Fonts.body)
                            .foregroundStyle(DS.secondaryLabel)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, DS.Space.m)
                            .padding(.top, DS.Space.m)
                    }
                    ForEach(groups, id: \.group) { section in
                        DisclosureGroup(isExpanded: expansion(for: section.group)) {
                            VStack(spacing: DS.Space.xxs) {
                                ForEach(section.rows, id: \.node) { row in
                                    SidebarRow(row: row, workspace: workspace, project: project)
                                }
                            }
                        } label: {
                            Label(section.group.title, systemImage: section.group.symbol)
                                .font(DS.Fonts.section)
                        }
                        .padding(.horizontal, DS.Space.m)
                    }
                    if showNotebook {
                        notebookButton
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            footer
        }
        .background {
            DS.textBackground.ignoresSafeArea(edges: .top)
        }
        .onChange(of: workspace.filter) { _, filter in
            if !filter.isEmpty { collapsedGroups.removeAll() }
        }
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            CommandHelpers.handleDroppedFiles(providers, workspace: workspace)
        }
    }

    private func expansion(for group: SidebarGroup) -> Binding<Bool> {
        Binding(
            get: { !collapsedGroups.contains(group) },
            set: { expanded in
                if expanded { collapsedGroups.remove(group) } else { collapsedGroups.insert(group) }
            })
    }

    private var notebookButton: some View {
        Button {
            let context = CommandContext(project: project, workspace: workspace, window: nil)
            CommandRegistry.run("view.notebook", registry: .standard, context: context)
        } label: {
            Label(String(localized: "Notebook"), systemImage: "book.closed")
                .font(DS.Fonts.body)
                .padding(.horizontal, DS.Space.m)
                .frame(maxWidth: .infinity, minHeight: DS.Size.gridRow, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(workspace.activeItem == project.state.notebookNode ? DS.sidebarSelection : Color.clear)
        .help(String(localized: "Open Notebook"))
    }

    private var filterField: some View {
        HStack(spacing: DS.Space.s) {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .font(.system(size: DS.Fonts.icon))
                .foregroundStyle(DS.tertiaryLabel)
            TextField(String(localized: "Filter"), text: $workspace.filter)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)
        }
        .padding(DS.Space.m)
        .padding(.bottom, DS.Space.m)
    }

    private var footer: some View {
        HStack {
            Button(action: onNew) {
                Image(systemName: "plus")
                    .font(.system(size: DS.Fonts.icon))
                    .foregroundStyle(DS.secondaryLabel)
                    .frame(width: DS.Size.statusBar, height: DS.Size.statusBar)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(String(localized: "New item"))
            Spacer()
        }
        .padding(.horizontal, DS.Space.s)
        .frame(height: DS.Size.statusBar)
        .overlay(alignment: .top) { Rectangle().fill(DS.separator).frame(height: 1) }
    }
}

/// One tree row: disclosure for folders, icon, name or rename field, derived
/// badge; click opens a tab, Return renames (UI §5).
struct SidebarRow: View {
    let row: SidebarTree.Row
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

    @State private var draft = ""

    var body: some View {
        HStack(spacing: DS.Space.xs) {
            if row.isFolder {
                Image(
                    systemName: workspace.expandedNodes.contains(row.node.id)
                        ? "chevron.down" : "chevron.right"
                )
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(DS.tertiaryLabel)
                .frame(width: 12)
                .onTapGesture {
                    if workspace.expandedNodes.contains(row.node.id) {
                        workspace.expandedNodes.remove(row.node.id)
                    } else {
                        workspace.expandedNodes.insert(row.node.id)
                    }
                }
            } else {
                Spacer().frame(width: 12)
            }
            Image(systemName: EditorRegistry.symbol(for: row.node))
                .font(.system(size: DS.Fonts.icon))
                .foregroundStyle(DS.secondaryLabel)
                .frame(width: 16)
            if workspace.renaming == row.node {
                TextField(String(localized: "Name"), text: $draft, onCommit: commitRename)
                    .textFieldStyle(.plain)
                    .font(DS.Fonts.body)
            } else {
                Text(project.state.itemName(row.node) ?? "—")
                    .font(DS.Fonts.body)
                    .lineLimit(1)
                if isDerived {
                    Image(systemName: "function")
                        .font(.system(size: 9))
                        .foregroundStyle(DS.tertiaryLabel)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, DS.Space.s + CGFloat(row.depth) * DS.Space.l)
        .padding(.trailing, DS.Space.m)
        .frame(height: 22)
        .contentShape(Rectangle())
        .background(
            workspace.selection == row.node && !row.node.isFolder
                ? DS.sidebarSelection : Color.clear
        )
        .onTapGesture(count: 2) { beginRename() }
        .onTapGesture {
            if row.node.isFolder {
                if workspace.expandedNodes.contains(row.node.id) {
                    workspace.expandedNodes.remove(row.node.id)
                } else {
                    workspace.expandedNodes.insert(row.node.id)
                }
            } else {
                workspace.open(row.node, state: project.state)
            }
        }
        .contextMenu { contextMenu }
    }

    private var isDerived: Bool {
        guard case .table(let id) = row.node,
            let table = project.state.tables[id]
        else { return false }
        return table.columns.contains {
            if case .derived = $0.source { return true }
            return false
        }
    }

    private func beginRename() {
        guard !row.node.isFolder else { return }
        draft = project.state.itemName(row.node) ?? ""
        workspace.renaming = row.node
    }

    private func commitRename() {
        guard !draft.isEmpty else {
            workspace.renaming = nil
            return
        }
        let node = row.node
        _ = project.perform(String(localized: "Rename")) { state in
            try state.rename(node, to: draft)
        }
        workspace.renaming = nil
    }

    @ViewBuilder private var contextMenu: some View {
        if !row.node.isFolder {
            Button(String(localized: "Open")) {
                workspace.open(row.node, state: project.state)
            }
            Button(String(localized: "Open in Split")) {
                workspace.openInSplit(row.node, state: project.state)
            }
            Button(String(localized: "Rename")) { beginRename() }
            Button(String(localized: "Duplicate")) {
                let node = row.node
                _ = project.perform(String(localized: "Duplicate")) { try $0.duplicate(node) }
            }
            Menu(String(localized: "Move To")) {
                ForEach(folders(), id: \.self) { id in
                    Button(project.state.folders[id]?.name ?? "") {
                        moveTo(id)
                    }
                }
            }
            let dependents = project.state.dependents(of: row.node)
            if !dependents.isEmpty {
                Menu(String(localized: "Dependents")) {
                    ForEach(dependents, id: \.id) { dependent in
                        Text(project.state.itemName(dependent) ?? "—")
                    }
                }
            }
            Divider()
            Button(String(localized: "Delete"), role: .destructive) {
                let node = row.node
                _ = project.perform(String(localized: "Delete")) { try $0.delete(node) }
                workspace.pruneTabs(state: project.state)
            }
        }
    }

    private func folders() -> [UUID] {
        project.state.folders.values
            .filter { $0.id != project.state.rootFolder }
            .map { $0.id }
            .sorted { (project.state.folders[$0]?.name ?? "") < (project.state.folders[$1]?.name ?? "") }
            .prepending(project.state.rootFolder)
    }

    private func moveTo(_ folder: UUID) {
        let node = row.node
        _ = project.perform(String(localized: "Move")) { state in
            try state.move(node, to: folder)
        }
    }
}

extension Array {
    fileprivate func prepending(_ element: Element) -> [Element] { [element] + self }
}

import DavisCore
import SwiftUI

/// The Quick Actions palette (UI §14.1): a 560 pt overlay in the upper third,
/// at most 8 results grouped Commands / Items / Help. Disabled commands stay
/// listed with their reason; Return runs, arrow keys navigate, Esc closes.
public struct CommandPalette: View {
    public struct Entry: Identifiable {
        public let id: String
        public let group: String
        public let title: String
        public let detail: String
        public let symbol: String?
        public let shortcut: String?
        public let disabled: String?
        public let action: () -> Void
    }

    @Binding var presented: Bool
    let context: CommandContext
    @State var query: String
    @State private var selected = 0
    @FocusState private var focused: Bool

    public init(
        presented: Binding<Bool>, context: CommandContext,
        query: String = ""
    ) {
        _presented = presented
        self.context = context
        _query = State(initialValue: query)
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: DS.Space.s) {
                Image(systemName: "sparkle.magnifyingglass")
                    .font(.system(size: DS.Fonts.icon))
                    .foregroundStyle(DS.secondaryLabel)
                TextField(
                    String(localized: "Type a command or item name"),
                    text: $query
                )
                .textFieldStyle(.plain)
                .font(DS.Fonts.body)
                .focused($focused)
                .onKeyPress(.return) {
                    run()
                    return .handled
                }
                .onKeyPress(.escape) {
                    presented = false
                    return .handled
                }
                .onKeyPress(keys: [.upArrow, .downArrow]) { press in
                    move(press.key == .upArrow ? -1 : 1)
                    return .handled
                }
            }
            .padding(DS.Space.l)
            .overlay(alignment: .bottom) {
                Rectangle().fill(DS.separator).frame(height: 1)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(grouped(), id: \.0) { group, indexedEntries in
                        Text(group)
                            .font(DS.Fonts.section)
                            .foregroundStyle(DS.secondaryLabel)
                            .padding(.horizontal, DS.Space.l)
                            .padding(.top, DS.Space.s)
                            .padding(.bottom, DS.Space.xxs)
                        ForEach(indexedEntries, id: \.entry.id) { index, entry in
                            row(entry, at: index)
                        }
                    }
                }
                .padding(.vertical, DS.Space.xs)
            }
            .frame(maxHeight: 8 * 34 + 60)
        }
        .frame(width: DS.Size.paletteWidth)
        .background(DS.windowBackground)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.card))
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.card)
                .stroke(DS.separator, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
        .onAppear {
            selectFirstEnabled()
        }
        .defaultFocus($focused, true)
        .task {
            // The native editor can reclaim first responder during the overlay's
            // insertion. Request search focus after that initial view update.
            await Task.yield()
            if presented { focused = true }
        }
        .onChange(of: query) { selectFirstEnabled() }
    }

    /// The initially highlighted row is the first *enabled* result.
    private func selectFirstEnabled() {
        selected = entries().firstIndex(where: { $0.disabled == nil }) ?? 0
    }

    /// The flat entry list (≤ 8) and its grouping.
    public func entries() -> [Entry] {
        Array(allEntries().prefix(8))
    }

    private func grouped() -> [(String, [(index: Int, entry: Entry)])] {
        var result: [(String, [(index: Int, entry: Entry)])] = []
        for (index, entry) in entries().enumerated() {
            if let last = result.indices.last, result[last].0 == entry.group {
                result[last].1.append((index, entry))
            } else {
                result.append((entry.group, [(index, entry)]))
            }
        }
        return result
    }

    private func allEntries() -> [Entry] {
        var entries: [Entry] = []
        let registry = CommandRegistry.standard
        var hits: [(index: Int, score: Int, enabled: Bool)] = []
        for (index, command) in registry.commands.enumerated() {
            let score =
                query.isEmpty
                ? 0
                : (FuzzyMatcher.match(query: query, title: command.paletteTitle)
                    ?? FuzzyMatcher.match(query: query, title: command.title))
            guard let score else { continue }
            hits.append(
                (index, score, command.isEnabled(context).isEnabled))
        }
        // Relevance first; enabled commands before disabled ones at equal
        // relevance; shorter titles first; registration order last.
        hits.sort { a, b in
            if a.score != b.score { return a.score > b.score }
            if a.enabled != b.enabled { return a.enabled }
            let ta = registry.commands[a.index].paletteTitle
            let tb = registry.commands[b.index].paletteTitle
            if ta.count != tb.count { return ta.count < tb.count }
            return a.index < b.index
        }
        for hit in hits {
            let command = registry.commands[hit.index]
            entries.append(
                Entry(
                    id: command.id, group: String(localized: "Commands"),
                    title: command.paletteTitle,
                    detail: command.menuPath.joined(separator: " ▸ "),
                    symbol: command.symbol, shortcut: command.shortcutText,
                    disabled: hit.enabled ? nil : reason(of: command.isEnabled(context)),
                    action: {
                        CommandRegistry.run(
                            command.id, registry: registry,
                            context: context)
                    }))
        }
        entries.append(contentsOf: itemEntries())
        return entries
    }

    private func reason(of availability: CommandAvailability) -> String? {
        if case .disabled(let reason) = availability, !reason.isEmpty {
            return reason
        }
        return nil
    }

    /// Sidebar items matching the query (name match, not fuzzy-subsequence
    /// across words — same case-insensitive contains as the sidebar filter).
    private func itemEntries() -> [Entry] {
        let rows = SidebarTree.rows(
            state: context.state, expanded: context.workspace.expandedNodes,
            filter: query)
        return rows.filter { !$0.isFolder }.map { row in
            Entry(
                id: "item.\(row.node.id.uuidString)",
                group: String(localized: "Items"),
                title: context.state.itemName(row.node) ?? "",
                detail: String(localized: "Open"),
                symbol: EditorRegistry.symbol(for: row.node),
                shortcut: nil, disabled: nil,
                action: {
                    context.workspace.open(row.node, state: context.state)
                })
        }
    }

    private func row(_ entry: Entry, at index: Int) -> some View {
        return HStack(spacing: DS.Space.m) {
            // The icon slot is fixed width whether or not a symbol exists.
            Group {
                if let symbol = entry.symbol {
                    Image(systemName: symbol)
                        .font(.system(size: DS.Fonts.icon))
                        .foregroundStyle(DS.secondaryLabel)
                }
            }
            .frame(width: 16)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.title).font(DS.Fonts.body)
                if let reason = entry.disabled {
                    Text(reason)
                        .font(DS.Fonts.dataMeta)
                        .foregroundStyle(DS.tertiaryLabel)
                }
            }
            Spacer()
            Text(entry.detail)
                .font(DS.Fonts.dataMeta)
                .foregroundStyle(DS.tertiaryLabel)
            if let shortcut = entry.shortcut {
                Text(shortcut)
                    .font(DS.Fonts.dataMeta)
                    .foregroundStyle(DS.secondaryLabel)
            }
        }
        .padding(.horizontal, DS.Space.l)
        .frame(height: 34)
        .contentShape(Rectangle())
        .background(index == selected ? DS.sidebarSelection : Color.clear)
        .foregroundStyle(entry.disabled == nil ? DS.label : DS.secondaryLabel)
        .onHover { isInside in
            if isInside { selected = index }
        }
        .onTapGesture {
            if entry.disabled == nil {
                entry.action()
                presented = false
            }
        }
    }

    private func move(_ delta: Int) {
        let count = entries().count
        guard count > 0 else { return }
        selected = (selected + delta + count) % count
    }

    private func run() {
        let all = entries()
        guard all.indices.contains(selected) else { return }
        let entry = all[selected]
        guard entry.disabled == nil else { return }
        entry.action()
        presented = false
    }
}

import SwiftUI

/// Separate Handbook window (900 × 640 pt, docs/04-instruction-and-samples.md §6.1).
/// Sidebar with search + table of contents; reading column with native `HelpMarkView`.
public struct HandbookWindow: View {
    public static let width = DS.Size.handbookDefaultWidth
    public static let height = DS.Size.handbookDefaultHeight

    let index: HandbookIndex
    @State private var selectedPageID: String
    @State private var searchQuery: String
    @State private var scrollAnchor: String?

    public init(
        index: HandbookIndex = .shared,
        initialPageID: String = "start-welcome",
        initialSearch: String = ""
    ) {
        self.index = index
        _selectedPageID = State(initialValue: initialPageID)
        _searchQuery = State(initialValue: initialSearch)
    }

    public var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: DS.Size.welcomeSidebar)
            Divider()
            detailPane
        }
        .frame(minWidth: DS.Size.handbookWidth, minHeight: DS.Size.handbookHeight)
        .onReceive(NotificationCenter.default.publisher(for: .davisOpenHandbookTopic)) { note in
            if let topic = note.object as? String, let target = HelpTopics.resolve(topic) {
                searchQuery = ""
                selectedPageID = target.pageID
                scrollAnchor = target.anchor
            }
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            HStack(spacing: DS.Space.xs) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(DS.secondaryLabel)
                TextField(String(localized: "Search handbook"), text: $searchQuery)
                    .textFieldStyle(.plain)
                    .font(DS.Fonts.body)
                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(DS.secondaryLabel)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(DS.Space.s)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.control)
                    .fill(DS.textBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.control)
                    .stroke(DS.separator, lineWidth: DS.Size.hairline)
            )
            .padding(DS.Space.m)

            Divider()

            if searchQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                contentsList
            } else {
                searchResultsList
            }
        }
        .background(DS.controlBackground.opacity(0.4))
    }

    private var contentsList: some View {
        List(selection: $selectedPageID) {
            ForEach(index.sections) { section in
                Section(section.title) {
                    ForEach(section.pageIDs, id: \.self) { pid in
                        if let page = index.page(id: pid) {
                            Text(page.title)
                                .font(DS.Fonts.body)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                                .tag(pid)
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }

    private var searchResultsList: some View {
        let hits = index.search(searchQuery)
        return Group {
            if hits.isEmpty {
                VStack(spacing: DS.Space.xs) {
                    Text(String(localized: "No matching pages"))
                        .font(DS.Fonts.body)
                        .foregroundStyle(DS.secondaryLabel)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(hits, selection: $selectedPageID) { hit in
                    VStack(alignment: .leading, spacing: DS.Space.xxs) {
                        Text(hit.page.title)
                            .font(DS.Fonts.bodySemibold)
                            .foregroundStyle(DS.label)
                        if !hit.page.summary.isEmpty {
                            Text(hit.page.summary)
                                .font(DS.Fonts.control)
                                .foregroundStyle(DS.secondaryLabel)
                                .lineLimit(2)
                        }
                    }
                    .padding(.vertical, DS.Space.xxs)
                    .tag(hit.page.id)
                }
                .listStyle(.sidebar)
            }
        }
    }

    private var detailPane: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.xl) {
                    if let doc = index.page(id: selectedPageID) {
                        HelpMarkView(document: doc) { pageID, anchor in
                            selectedPageID = pageID
                            scrollAnchor = anchor
                        }
                        .id(doc.id)
                        Divider()
                        footerNav(for: doc.id)
                    } else {
                        Text(String(localized: "Select a page from the contents."))
                            .font(DS.Fonts.body)
                            .foregroundStyle(DS.secondaryLabel)
                    }
                }
                .padding(DS.Space.xxl)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .background(DS.windowBackground)
            .onChange(of: selectedPageID) { _, pageID in
                proxy.scrollTo(scrollAnchor ?? pageID, anchor: .top)
                scrollAnchor = nil
            }
            .onChange(of: scrollAnchor) { _, newAnchor in
                if let anc = newAnchor {
                    proxy.scrollTo(anc, anchor: .top)
                }
            }
        }
    }

    private func footerNav(for pageID: String) -> some View {
        HStack {
            if let prev = index.previousPage(before: pageID) {
                Button {
                    selectedPageID = prev.id
                } label: {
                    Label(prev.title, systemImage: "chevron.left")
                }
                .buttonStyle(.link)
            }
            Spacer()
            if let next = index.nextPage(after: pageID) {
                Button {
                    selectedPageID = next.id
                } label: {
                    HStack(spacing: DS.Space.xs) {
                        Text(next.title)
                        Image(systemName: "chevron.right")
                    }
                }
                .buttonStyle(.link)
            }
        }
        .frame(maxWidth: DS.Size.readingColumn)
    }
}

public extension Notification.Name {
    static let davisOpenHandbookTopic = Notification.Name("davis.openHandbookTopic")
}

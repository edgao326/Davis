import DavisCore
import DavisFormula
import SwiftUI

/// The `ƒ` popover over the formula editor (UI §7): search, category list,
/// and for the selected function its signature, one-sentence summary and an
/// example. Double-click (or the Insert button) inserts the signature.
struct FunctionBrowser: View {
    /// Called with the text to insert at the caret.
    let insert: (String) -> Void

    @State private var query = ""
    @State private var category: FunctionCategory = .basic
    @State private var selected: String?

    private var entries: [FunctionEntry] {
        FunctionLibrary.all
            .filter { entry in
                query.isEmpty
                    || entry.name.localizedCaseInsensitiveContains(query)
                    || entry.summary.localizedCaseInsensitiveContains(query)
            }
            .filter { query.isEmpty ? $0.category == category : true }
            .sorted { $0.name < $1.name }
    }

    private var current: FunctionEntry? {
        entries.first { $0.name == selected } ?? entries.first
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField(
                String(localized: "Search functions"), text: $query
            )
            .textFieldStyle(.roundedBorder)
            .padding(DS.Space.m)
            HStack(spacing: 0) {
                // Category column as plain rows — a List's selected row can
                // render as an opaque dark block in this context.
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(FunctionCategory.allCases, id: \.self) { item in
                        Text(item.rawValue)
                            .font(DS.Fonts.control)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, DS.Space.m)
                            .padding(.vertical, DS.Space.xxs)
                            .background(
                                item == category && query.isEmpty
                                    ? DS.sidebarSelection : Color.clear
                            )
                            .contentShape(Rectangle())
                            .onTapGesture { category = item }
                    }
                    Spacer(minLength: 0)
                }
                .frame(width: 110)
                List(entries, id: \.name, selection: $selected) { entry in
                    Text(entry.name)
                }
                .frame(minWidth: 130, maxWidth: .infinity)
            }
            .frame(height: 180)
            if let entry = current {
                VStack(alignment: .leading, spacing: DS.Space.xs) {
                    Text(entry.signature)
                        .font(DS.Fonts.code)
                    Text(entry.summary)
                        .font(DS.Fonts.control)
                        .foregroundStyle(DS.secondaryLabel)
                    Text(String(localized: "Example: \(entry.example)"))
                        .font(DS.Fonts.dataMeta)
                        .foregroundStyle(DS.tertiaryLabel)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(DS.Space.m)
            }
        }
        .frame(maxWidth: 420)
        .onTapGesture(count: 2) {
            if let entry = current { insertText(entry) }
        }
    }

    private func insertText(_ entry: FunctionEntry) {
        let signature = entry.signature
        let nameEnd = signature.firstIndex(of: "(") ?? signature.endIndex
        insert("\(signature[signature.startIndex..<nameEnd])()")
    }
}

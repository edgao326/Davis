import SwiftUI

/// The Keyboard Shortcuts window (UI §14.3): every registered command that
/// has a shortcut, grouped by menu, from the same registry.
public struct ShortcutsView: View {
    private let groups: [(String, [AppCommand])]

    public init() {
        var groups: [(String, [AppCommand])] = []
        for menu in ["File", "Edit", "View", "Table", "Matrix", "Window", "Help"] {
            let items = CommandRegistry.standard.menuItems(menu)
                .filter { $0.shortcutText != nil }
            if !items.isEmpty { groups.append((menu, items)) }
        }
        self.groups = groups
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.m) {
                ForEach(groups, id: \.0) { menu, commands in
                    Text(menu).font(DS.Fonts.section)
                    ForEach(commands, id: \.id) { command in
                        HStack {
                            Text(command.title)
                                .font(DS.Fonts.body)
                            Spacer()
                            Text(command.shortcutText ?? "")
                                .font(DS.Fonts.status)
                                .foregroundStyle(DS.secondaryLabel)
                        }
                    }
                }
            }
            .padding(DS.Space.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: 320, height: 420)
    }
}

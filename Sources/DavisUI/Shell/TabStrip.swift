import DavisCore
import SwiftUI

/// One 30 pt editor tab strip: kind icon, name, close on hover, `＋` at the
/// end (UI §6). Tabs reorder by dragging; middle-click closes.
public struct TabStrip: View {
    @Bindable var workspace: WorkspaceModel
    let pane: Int
    let project: ProjectModel
    let onNew: () -> Void

    @State private var hovered: NodeRef?

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(workspace.panes[pane].tabs, id: \.id) { tab in
                tabView(tab)
            }
            Button(action: onNew) {
                Image(systemName: "plus")
                    .font(.system(size: DS.Fonts.icon))
                    .foregroundStyle(DS.secondaryLabel)
            }
            .buttonStyle(.plain)
            .help(String(localized: "New item"))
            .padding(.horizontal, DS.Space.m)
            Spacer(minLength: 0)
        }
        .frame(height: DS.Size.tabBar)
        .background(DS.controlBackground)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DS.separator).frame(height: 1)
        }
    }

    private func tabView(_ tab: NodeRef) -> some View {
        let isActive = workspace.panes[pane].activeTab == tab
        let isFocusedPane = workspace.focusedPane == pane
        return HStack(spacing: DS.Space.xs) {
            Image(systemName: EditorRegistry.symbol(for: tab))
                .font(.system(size: DS.Fonts.icon))
                .foregroundStyle(DS.secondaryLabel)
            Text(project.state.itemName(tab) ?? "—")
                .font(DS.Fonts.body)
                .lineLimit(1)
            if hovered == tab || isActive {
                Button {
                    workspace.closeTab(tab, pane: pane)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(DS.secondaryLabel)
                }
                .buttonStyle(.plain)
                .help(String(localized: "Close Tab"))
            } else {
                Spacer().frame(width: 12)
            }
        }
        .padding(.horizontal, DS.Space.m)
        .frame(height: DS.Size.tabBar - 1)
        .contentShape(Rectangle())
        .background(isActive ? DS.textBackground : Color.clear)
        .overlay(alignment: .bottom) {
            if isActive {
                Rectangle().fill(DS.accent).frame(height: DS.Size.roleBar)
            }
        }
        .overlay(alignment: .trailing) {
            Rectangle().fill(DS.separator).frame(width: 1)
        }
        .foregroundStyle(isActive && isFocusedPane ? DS.label : DS.secondaryLabel)
        .onHover { hovered = $0 ? tab : nil }
        .onTapGesture { workspace.activateTab(tab, pane: pane) }
        .onTapGesture(count: 1) {}
        .contextMenu {
            Button(String(localized: "Close Tab")) {
                workspace.closeTab(tab, pane: pane)
            }
            if workspace.splitVisible {
                Button(String(localized: "Move to Other Pane")) {
                    workspace.moveToOtherPane(tab, pane: pane)
                }
            }
        }
        .draggable(tab.id.uuidString) {
            Label(project.state.itemName(tab) ?? "", systemImage: EditorRegistry.symbol(for: tab))
        }
        .dropDestination(for: String.self) { items, _ in
            guard let uuidString = items.first, let id = UUID(uuidString: uuidString),
                let source = workspace.panes[pane].tabs.first(where: { $0.id == id }),
                let target = workspace.panes[pane].tabs.firstIndex(of: tab)
            else {
                return false
            }
            workspace.moveTab(source, pane: pane, to: target)
            return true
        }
    }
}

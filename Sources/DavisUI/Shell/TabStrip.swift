import DavisCore
import SwiftUI

/// One 30 pt editor tab strip: kind icon, name, close on hover, `＋` at the
/// end (UI §6). Tabs reorder by dragging; middle-click closes.
public struct TabStrip: View {
    @Bindable var workspace: WorkspaceModel
    let pane: Int
    let project: ProjectModel
    let onNew: () -> Void
    let onClose: (NodeRef, Int) -> Void

    @State private var hovered: NodeRef?

    public var body: some View {
        if let currentPane = workspace.pane(at: pane) {
            strip(for: currentPane)
        }
    }

    private func strip(for currentPane: WorkspaceState.Pane) -> some View {
        HStack(spacing: 0) {
            ForEach(currentPane.tabs, id: \.id) { tab in
                tabView(tab, isActive: currentPane.activeTab == tab)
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

    private func tabView(_ tab: NodeRef, isActive: Bool) -> some View {
        let isFocusedPane = workspace.focusedPane == pane
        return HStack(spacing: DS.Space.xs) {
            Image(systemName: EditorRegistry.symbol(for: tab))
                .font(.system(size: DS.Fonts.icon))
                .foregroundStyle(DS.secondaryLabel)
            Text(project.state.itemName(tab) ?? "—")
                .font(DS.Fonts.body)
                .lineLimit(1)
            if project.hasUnsavedChanges(in: tab) {
                Circle()
                    .fill(DS.secondaryLabel)
                    .frame(width: DS.Space.xs, height: DS.Space.xs)
                    .help(String(localized: "Unsaved Changes"))
                    .accessibilityLabel(String(localized: "Unsaved Changes"))
            }
            if hovered == tab || isActive {
                TabCloseButton {
                    onClose(tab, pane)
                }
            } else {
                Color.clear.frame(width: DS.Space.xl, height: DS.Space.xl)
            }
        }
        .padding(.horizontal, DS.Space.m)
        .frame(height: DS.Size.tabBar - 1)
        .contentShape(Rectangle())
        .background(isActive ? DS.textBackground : Color.clear)
        .overlay(alignment: .trailing) {
            Rectangle().fill(DS.separator).frame(width: 1)
        }
        .foregroundStyle(isActive && isFocusedPane ? DS.label : DS.secondaryLabel)
        .onHover { hovered = $0 ? tab : nil }
        .onTapGesture { workspace.activateTab(tab, pane: pane) }
        .contextMenu {
            Button(String(localized: "Close Tab")) {
                onClose(tab, pane)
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
                let currentPane = workspace.pane(at: pane),
                let source = currentPane.tabs.first(where: { $0.id == id }),
                let target = currentPane.tabs.firstIndex(of: tab)
            else {
                return false
            }
            workspace.moveTab(source, pane: pane, to: target)
            return true
        }
    }
}

private struct TabCloseButton: View {
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(DS.Fonts.tabClose)
                .foregroundStyle(hovered ? DS.label : DS.secondaryLabel)
                .frame(width: DS.Space.xl, height: DS.Space.xl)
                .background(hovered ? DS.separator : Color.clear, in: .rect(cornerRadius: DS.Radius.control))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityLabel(String(localized: "Close Tab"))
        .help(String(localized: "Close Tab"))
    }
}

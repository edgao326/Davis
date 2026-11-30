import DavisCore
import SwiftUI
import UniformTypeIdentifiers

/// One or two editor panes (UI §6): a tab strip over the editor the registry
/// supplies for the active item's kind.
public struct EditorArea: View {
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel
    let onNew: () -> Void
    let onImport: () -> Void
    let onClose: (NodeRef, Int) -> Void

    public var body: some View {
        HStack(spacing: 0) {
            paneView(0)
            if workspace.splitVisible, workspace.panes.count > 1 {
                Rectangle().fill(DS.separator).frame(width: 1)
                paneView(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            CommandHelpers.handleDroppedFiles(providers, workspace: workspace)
        }
    }

    private func paneView(_ pane: Int) -> some View {
        VStack(spacing: 0) {
            TabStrip(workspace: workspace, pane: pane, project: project, onNew: onNew, onClose: onClose)
            Group {
                if let node = workspace.pane(at: pane)?.activeTab {
                    EditorRegistry.editor(for: node, project: project, workspace: workspace)
                } else {
                    emptyState
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DS.textBackground)
            .contentShape(Rectangle())
            .onTapGesture {
                if workspace.pane(at: pane) != nil { workspace.focusedPane = pane }
            }
        }
    }

    /// Empty project / nothing open (UI §15): "Start with your data."
    private var emptyState: some View {
        VStack(spacing: DS.Space.l) {
            Text(String(localized: "Start with your data."))
                .font(DS.Fonts.body)
                .foregroundStyle(DS.secondaryLabel)
            HStack(spacing: DS.Space.l) {
                Button(String(localized: "Import Data…")) { onImport() }
                Button(String(localized: "New Table")) { onNew() }
            }
            .controlSize(.regular)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

import AppKit
import DavisCore

@MainActor
enum TabClosing {
    static func request(
        _ node: NodeRef, pane: Int, project: ProjectModel,
        workspace: WorkspaceModel, window: NSWindow?
    ) {
        guard workspace.pane(at: pane)?.tabs.contains(node) == true else { return }
        guard project.hasUnsavedChanges(in: node) else {
            workspace.closeTab(node, pane: pane)
            return
        }
        let alert = NSAlert()
        alert.messageText = String(localized: "Close tab with unsaved changes?")
        alert.informativeText = String(localized: "Closing this tab won’t discard its changes. You can reopen it from the sidebar or save the project later.")
        alert.addButton(withTitle: String(localized: "Cancel"))
        alert.addButton(withTitle: String(localized: "Close Tab"))
        if let window {
            alert.beginSheetModal(for: window) { response in
                if response == .alertSecondButtonReturn { workspace.closeTab(node, pane: pane) }
            }
        } else if alert.runModal() == .alertSecondButtonReturn {
            workspace.closeTab(node, pane: pane)
        }
    }
}

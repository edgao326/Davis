import DavisCore
import SwiftUI

/// Read-only stand-in editors for this part: they let the shell be exercised
/// and snapshotted before the real editors arrive (part-2 brief, decisions).
public enum StandInEditors {
    public static func register() {
        EditorRegistry.register(
            "table",
            EditorRegistration(
                inspectorTabs: ["Format"],
                make: { node, project, workspace in
                    AnyView(
                        TableEditorView(
                            tableID: node.id, workspace: workspace,
                            project: project))
                },
                inspector: { _, node, project, workspace in
                    AnyView(
                        TableInspector(
                            tableID: node.id, workspace: workspace,
                            project: project))
                }))
        EditorRegistry.register(
            "matrix",
            EditorRegistration(
                inspectorTabs: ["Format"],
                make: { node, project, workspace in
                    AnyView(
                        MatrixEditorView(
                            matrixID: node.id, workspace: workspace,
                            project: project))
                },
                inspector: { _, node, project, workspace in
                    AnyView(
                        MatrixInspector(
                            matrixID: node.id, workspace: workspace,
                            project: project))
                }))
        EditorRegistry.register(
            "note",
            EditorRegistration(
                inspectorTabs: ["Format"],
                make: { node, project, _ in
                    AnyView(NoteEditorView(noteID: node.id, project: project))
                },
                inspector: { _, _, _, _ in AnyView(EmptyView()) }))
        EditorRegistry.register(
            "figure",
            EditorRegistration(
                inspectorTabs: ["Format"],
                make: { _, _, _ in
                    AnyView(
                        Text(String(localized: "This figure cannot be shown yet."))
                            .font(DS.Fonts.body)
                            .foregroundStyle(DS.secondaryLabel)
                            .frame(maxWidth: .infinity, maxHeight: .infinity))
                },
                inspector: { _, _, _, _ in AnyView(EmptyView()) }))
    }
}

import DavisCore
import SwiftUI

/// Read-only stand-in editors for this part: they let the shell be exercised
/// and snapshotted before the real editors arrive (part-2 brief, decisions).
public enum StandInEditors {
    public static func register() {
        EditorRegistry.register(
            "table",
            EditorRegistration(
                inspectorTabs: ["Format", "Analysis"],
                make: { node, project, workspace in
                    AnyView(
                        TableEditorView(
                            tableID: node.id, workspace: workspace,
                            project: project
                        )
                        .id(node.id))
                },
                inspector: { tab, node, project, workspace in
                    if tab == "Analysis" {
                        return AnyView(
                            AnalysisTab(
                                figureID: nil, project: project, workspace: workspace))
                    }
                    return AnyView(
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
                            project: project
                        )
                        .id(node.id))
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
                make: { node, project, workspace in
                    AnyView(
                        NoteEditorView(
                            noteID: node.id, workspace: workspace, project: project))
                },
                inspector: { _, _, _, _ in AnyView(EmptyView()) }))
        EditorRegistry.register(
            "figure",
            EditorRegistration(
                inspectorTabs: ["Format", "Data", "Analysis"],
                make: { node, project, workspace in
                    AnyView(
                        FigureEditorView(
                            figureID: node.id, workspace: workspace, project: project)
                            .id(node.id))
                },
                inspector: { tab, node, project, workspace in
                    if tab == "Data" {
                        return AnyView(
                            FigureDataTab(
                                figureID: node.id, workspace: workspace, project: project))
                    }
                    if tab == "Analysis" {
                        return AnyView(
                            AnalysisTab(
                                figureID: node.id, project: project, workspace: workspace))
                    }
                    return AnyView(
                        FigureInspector(
                            figureID: node.id, workspace: workspace, project: project))
                }))
    }
}

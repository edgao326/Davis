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
                make: { node, project, _ in AnyView(MatrixStandIn(node: node, project: project)) },
                inspector: { _, _, _, _ in AnyView(EmptyView()) }))
        EditorRegistry.register(
            "note",
            EditorRegistration(
                inspectorTabs: ["Format"],
                make: { node, project, _ in AnyView(NoteStandIn(node: node, project: project)) },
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

/// A non-editable listing of a matrix.
struct MatrixStandIn: View {
    let node: NodeRef
    let project: ProjectModel

    var body: some View {
        let _ = project.revision
        guard let matrix = project.state.matrices[node.id] else {
            return AnyView(EmptyView())
        }
        return AnyView(
            ScrollView([.horizontal, .vertical]) {
                LazyVGrid(
                    columns: [GridItem](
                        repeating: GridItem(.fixed(DS.Size.gridColumn)),
                        count: matrix.columns),
                    spacing: 0
                ) {
                    ForEach(0..<min(matrix.rows, 50), id: \.self) { row in
                        ForEach(0..<matrix.columns, id: \.self) { column in
                            let value = matrix.values[row * matrix.columns + column]
                            Text(value.isNaN ? "" : "\(value)")
                                .font(DS.Fonts.data)
                                .frame(
                                    width: DS.Size.gridColumn,
                                    height: DS.Size.gridRow
                                )
                                .border(DS.gridLine, width: 0.5)
                        }
                    }
                }
                .padding(DS.Space.l)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(DS.textBackground))
    }
}

/// The note text, read-only.
struct NoteStandIn: View {
    let node: NodeRef
    let project: ProjectModel

    var body: some View {
        let _ = project.revision
        let text = project.state.notes[node.id]?.text ?? ""
        return ScrollView {
            Text(text.isEmpty ? String(localized: "No text.") : text)
                .font(DS.Fonts.body)
                .foregroundStyle(text.isEmpty ? DS.secondaryLabel : DS.label)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(DS.Space.l)
        }
        .background(DS.textBackground)
    }
}

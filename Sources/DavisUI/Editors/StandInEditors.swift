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
                make: { node, project in AnyView(TableStandIn(node: node, project: project)) },
                inspector: { tab, node, project in
                    AnyView(TableStandInInspector(node: node, project: project))
                }))
        EditorRegistry.register(
            "matrix",
            EditorRegistration(
                inspectorTabs: ["Format"],
                make: { node, project in AnyView(MatrixStandIn(node: node, project: project)) },
                inspector: { _, _, _ in AnyView(EmptyView()) }))
        EditorRegistry.register(
            "note",
            EditorRegistration(
                inspectorTabs: ["Format"],
                make: { node, project in AnyView(NoteStandIn(node: node, project: project)) },
                inspector: { _, _, _ in AnyView(EmptyView()) }))
        EditorRegistry.register(
            "figure",
            EditorRegistration(
                inspectorTabs: ["Format"],
                make: { _, _ in
                    AnyView(
                        Text(String(localized: "This figure cannot be shown yet."))
                            .font(DS.Fonts.body)
                            .foregroundStyle(DS.secondaryLabel)
                            .frame(maxWidth: .infinity, maxHeight: .infinity))
                },
                inspector: { _, _, _ in AnyView(EmptyView()) }))
    }
}

/// A non-editable listing of the first rows of a table.
struct TableStandIn: View {
    let node: NodeRef
    let project: ProjectModel

    var body: some View {
        let _ = project.revision
        guard let table = project.state.tables[node.id] else {
            return AnyView(EmptyView())
        }
        return AnyView(
            ScrollView([.horizontal, .vertical]) {
                Grid(
                    alignment: .trailing, horizontalSpacing: DS.Space.l,
                    verticalSpacing: DS.Space.xs
                ) {
                    GridRow {
                        ForEach(table.columns, id: \.id) { column in
                            Text(column.name).font(DS.Fonts.dataHeader)
                        }
                    }
                    ForEach(0..<min(table.rowCount, 50), id: \.self) { row in
                        GridRow {
                            ForEach(table.columns, id: \.id) { column in
                                Text(cellText(column, row))
                                    .font(DS.Fonts.data)
                                    .foregroundStyle(DS.secondaryLabel)
                            }
                        }
                    }
                }
                .padding(DS.Space.l)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(DS.textBackground))
    }

    private func cellText(_ column: Column, _ row: Int) -> String {
        switch column.values {
        case .number(let values), .date(let values):
            guard row < values.count, !values[row].isNaN else { return "" }
            return "\(values[row])"
        case .text(let values):
            return row < values.count ? values[row] : ""
        }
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

/// The stand-in Format tab: a Table section with read-only info.
struct TableStandInInspector: View {
    let node: NodeRef
    let project: ProjectModel

    var body: some View {
        let _ = project.revision
        guard let table = project.state.tables[node.id] else {
            return AnyView(EmptyView())
        }
        return AnyView(
            InspectorSection(title: String(localized: "Table")) {
                InspectorRow(label: String(localized: "Name")) {
                    Text(table.name).font(DS.Fonts.control)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                InspectorRow(label: String(localized: "Size")) {
                    Text("\(table.rowCount) × \(table.columns.count)")
                        .font(DS.Fonts.control)
                        .foregroundStyle(DS.secondaryLabel)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            })
    }
}

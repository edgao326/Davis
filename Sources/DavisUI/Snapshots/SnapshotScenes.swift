import DavisCore
import SwiftUI

/// Off-screen snapshot scenes for `Davis --snapshot` (part-2 brief M0). Each
/// scene root gets an explicit `.frame` so the hosting view does not resize.
public enum SnapshotScenes {
    /// Scene names in run order.
    public static let names = ["shell-empty", "shell-two-panes", "shell-min-size", "palette"]

    public static let defaultSize = CGSize(width: 1280, height: 800)
    public static let minSize = CGSize(width: 960, height: 600)

    /// The view and window content size for `name`, or nil if unknown.
    public static func scene(_ name: String) -> (AnyView, CGSize)? {
        switch name {
        case "shell-empty":
            return (AnyView(ProjectWindow(document: DavisDocument())), defaultSize)
        case "shell-two-panes":
            return (AnyView(ProjectWindow(document: twoPanesDocument())), defaultSize)
        case "shell-min-size":
            return (AnyView(ProjectWindow(document: minSizeDocument())), minSize)
        case "palette":
            return (
                AnyView(
                    ProjectWindow(
                        document: twoPanesDocument(),
                        paletteQuery: "col")), defaultSize
            )
        default:
            return nil
        }
    }

    /// A project with folders "Data" (Table1, Calibration) and "Figures"
    /// (Graph1) plus a note; split view, two tabs per pane, inspector and
    /// panel visible, Table1 selected (part-2 brief M0 snapshot list).
    public static func twoPanesDocument() -> DavisDocument {
        var state = ProjectState()
        let dataFolder = (try? state.addFolder(name: "Data")) ?? state.rootFolder
        let figuresFolder = (try? state.addFolder(name: "Figures")) ?? state.rootFolder
        let table1 =
            (try? state.addTable(
                name: "Table1", rows: 30, columns: 2,
                in: dataFolder)) ?? UUID()
        let calibration =
            (try? state.addTable(
                name: "Calibration", rows: 30,
                columns: 2, in: dataFolder)) ?? UUID()
        let graph1 = (try? state.addFigure(name: "Graph1", in: figuresFolder)) ?? UUID()
        let notes = (try? state.addNote(name: "Notes")) ?? UUID()
        var x = [Double](repeating: .nan, count: 30)
        var y = [Double](repeating: .nan, count: 30)
        for (i, v) in [1, 2, 3, 4, 5, 5.5, 6, 8, 11].enumerated() { x[i] = v }
        for (i, v) in [2, 3.1, 4.4, 6.1, 7, 7.2, 6.6, 7.9, 3.2].enumerated() { y[i] = v }
        _ = try? state.setValues(table: table1, column: 0, values: x)
        _ = try? state.setValues(table: table1, column: 1, values: y)

        var workspace = WorkspaceState()
        workspace.splitVisible = true
        workspace.divider = 0.5
        workspace.panes = [
            WorkspaceState.Pane(
                tabs: [.table(table1), .table(calibration)],
                activeTab: .table(table1)),
            WorkspaceState.Pane(
                tabs: [.figure(graph1), .note(notes)],
                activeTab: .figure(graph1)),
        ]
        workspace.focusedPane = 0
        workspace.sidebarVisible = true
        workspace.inspectorVisible = true
        workspace.inspectorTab = "Format"
        workspace.panelVisible = true
        workspace.expandedNodes = [dataFolder, figuresFolder]

        let document = DavisDocument(state: state, workspace: workspace)
        document.workspace.selection = .table(table1)
        return document
    }

    /// The two-panes project with the inspector collapsed — the plausible
    /// minimum-width configuration (960 × 600).
    public static func minSizeDocument() -> DavisDocument {
        let document = twoPanesDocument()
        document.workspace.inspectorVisible = false
        return document
    }
}

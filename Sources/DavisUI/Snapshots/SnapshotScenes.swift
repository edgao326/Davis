import DavisCore
import DavisNumerics
import SwiftUI

/// Off-screen snapshot scenes for `Davis --snapshot` (part-2 brief M0). Each
/// scene root gets an explicit `.frame` so the hosting view does not resize.
public enum SnapshotScenes {
    /// Scene names in run order.
    public static let names = [
        "shell-empty", "shell-two-panes", "shell-min-size", "palette",
        "grid-basic", "table-s03", "table-formula", "table-formula-error",
    ]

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
        case "grid-basic":
            return (AnyView(ProjectWindow(document: gridDocument())), defaultSize)
        case "table-s03":
            return (AnyView(ProjectWindow(document: s03Document())), defaultSize)
        case "table-formula":
            return (
                AnyView(ProjectWindow(document: formulaDocument(error: false))),
                defaultSize
            )
        case "table-formula-error":
            return (
                AnyView(ProjectWindow(document: formulaDocument(error: true))),
                defaultSize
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

    /// `grid-basic`: a plain numeric table in a single pane, a cell range
    /// selected, inspector and panel hidden.
    public static func gridDocument() -> DavisDocument {
        var state = ProjectState()
        let table = (try? state.addTable(name: "Table1", rows: 30, columns: 4)) ?? UUID()
        for column in 0..<4 {
            var values = [Double](repeating: .nan, count: 30)
            for row in 0..<30 { values[row] = Double(row + 1) * (1 + Double(column)) }
            _ = try? state.setValues(table: table, column: column, values: values)
        }
        var workspace = WorkspaceState()
        workspace.panes = [
            WorkspaceState.Pane(tabs: [.table(table)], activeTab: .table(table))
        ]
        workspace.inspectorVisible = false
        workspace.panelVisible = false
        let document = DavisDocument(state: state, workspace: workspace)
        document.workspace.selection = .table(table)
        document.workspace.tableSelection = .cells(
            anchor: GridPoint(row: 1, column: 0), active: GridPoint(row: 4, column: 1))
        return document
    }

    /// `table-s03`: the S03 data — x, y, dx, dy with roles X, Y, xErr, yErr,
    /// 3 decimals, column `y` selected, inspector on Format (M4 accept).
    public static func s03Document() -> DavisDocument {
        var state = ProjectState()
        let table = (try? state.addTable(name: "Table1", rows: 9, columns: 4)) ?? UUID()
        let data = ReferenceData.S03()
        let specs: [(String, ColumnRole, [Double]?)] = [
            ("x", .x, data.x),
            ("y", .y, data.y),
            ("dx", .xError, data.xError),
            ("dy", .yError, data.yError),
        ]
        for (index, spec) in specs.enumerated() {
            _ = try? state.setColumnName(table: table, column: index, name: spec.0)
            _ = try? state.setColumnRole(table: table, column: index, role: spec.1)
            _ = try? state.setColumnFormat(
                table: table, column: index, format: .decimal(places: 3))
            if let values = spec.2 {
                _ = try? state.setValues(table: table, column: index, values: values)
            }
        }
        var workspace = WorkspaceState()
        workspace.panes = [
            WorkspaceState.Pane(tabs: [.table(table)], activeTab: .table(table))
        ]
        workspace.inspectorVisible = true
        workspace.inspectorTab = "Format"
        workspace.panelVisible = false
        let document = DavisDocument(state: state, workspace: workspace)
        document.workspace.selection = .table(table)
        document.workspace.tableSelection = .columns([1], active: 1)
        return document
    }

    /// `table-formula` / `table-formula-error`: a table whose second column is
    /// a formula column (`col("x")*2`, or the invalid `sine(1)`), selected,
    /// with the function browser shown.
    public static func formulaDocument(error: Bool) -> DavisDocument {
        var state = ProjectState()
        let table = (try? state.addTable(name: "Table1", rows: 9, columns: 2)) ?? UUID()
        _ = try? state.setColumnName(table: table, column: 0, name: "x")
        _ = try? state.setColumnName(table: table, column: 1, name: "y")
        _ = try? state.setColumnRole(table: table, column: 0, role: .x)
        var x = [Double](repeating: .nan, count: 9)
        for (i, v) in [1.0, 2.2, 3, 4, 5.5, 7, 9.2, 10, 11].enumerated() { x[i] = v }
        _ = try? state.setValues(table: table, column: 0, values: x)
        var workspace = WorkspaceState()
        workspace.panes = [
            WorkspaceState.Pane(tabs: [.table(table)], activeTab: .table(table))
        ]
        workspace.inspectorVisible = true
        workspace.inspectorTab = "Format"
        workspace.panelVisible = false
        let document = DavisDocument(state: state, workspace: workspace)
        let expression = error ? "sine(1)" : "col(\"x\")*2"
        if let column = state.tables[table]?.columns[1].id {
            _ = document.project.perform(String(localized: "Edit Formula")) { s in
                _ = try s.addDerivation(
                    name: "Column formula",
                    spec: .columnFormula(
                        ColumnFormulaSpec(
                            table: table, column: column, expression: expression)))
            }
        }
        document.workspace.selection = .table(table)
        document.workspace.tableSelection = .columns([1], active: 1)
        document.workspace.showFunctionBrowser = !error
        return document
    }
}

import DavisCore
import DavisNumerics
import SwiftUI

/// Off-screen snapshot scenes for `Davis --snapshot` (part-2 brief M0). Each
/// scene root gets an explicit `.frame` so the hosting view does not resize.
public enum SnapshotScenes {
    public static let names = [
        "shell-empty", "shell-two-panes", "shell-min-size", "palette",
        "grid-basic", "table-empty", "table-s03", "table-metadata", "table-formula", "table-formula-error",
        "import-sheet", "import-sheet-european", "paste-preview", "prepare-data", "prepared-table",
        "matrix", "note", "results-panel", "settings-general", "settings-tables",
        "settings-figures", "settings-fitting",
        "figure-s03", "figure-linear-fit", "figure-zoomed-linear-fit",
        "figure-inspector-figure", "figure-inspector-axes",
        "figure-inspector-series", "figure-inspector-text", "figure-series-data", "figure-function-sheet",
        "plot-gallery", "figure-two-axes", "figure-axis-assignment", "figure-panels", "figure-added-layer", "figure-histogram-bins",
        "analysis-gauss", "analysis-custom-fit",
        "analysis-multipeak", "analysis-fft-filter",
        "results-fit-card",
        "welcome-samples", "welcome-samples-wrapping", "welcome-learn",
        "guide-bar", "guide-bar-details",
        "handbook-page", "handbook-search", "handbook-learn",
        "console", "script-editor", "console-no-python",
        "import-image", "find-replace",
        "3d-function", "3d-matrix", "3d-scatter", "3d-line", "3d-bars",
    ] + functionBarSceneNames + statisticsStudySceneNames + notebookSceneNames + diagnosticSceneNames

    public static let defaultSize = CGSize(width: 1280, height: 800)
    public static let minSize = CGSize(width: 960, height: 600)
    public static let importSize = CGSize(
        width: DS.Size.importSheetWidth, height: DS.Size.importSheetHeight)
    public static let settingsSize = CGSize(
        width: DS.Size.settingsWidth, height: DS.Size.settingsHeight)

    /// The view and window content size for `name`, or nil if unknown.
    public static func scene(_ name: String) -> (AnyView, CGSize)? {
        switch name {
        case "shell-empty":
            return (AnyView(ProjectWindow(document: DavisDocument())), defaultSize)
        case "shell-two-panes":
            return (AnyView(ProjectWindow(document: editedTwoPanesDocument())), defaultSize)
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
        case "table-empty":
            return (AnyView(ProjectWindow(document: emptyTableDocument())), defaultSize)
        case "table-s03":
            return (AnyView(ProjectWindow(document: s03Document())), defaultSize)
        case "table-metadata":
            return (AnyView(ProjectWindow(document: s03Document(showMetadata: true))), defaultSize)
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
        case "import-sheet":
            return (
                AnyView(
                    ImportSheet(
                        model: importSheetModel(), onCancel: {}, onImport: {})),
                importSize
            )
        case "import-sheet-european":
            return (
                AnyView(
                    ImportSheet(
                        model: europeanImportSheetModel(), onCancel: {}, onImport: {})),
                importSize
            )
        case "matrix":
            return (AnyView(ProjectWindow(document: matrixDocument())), defaultSize)
        case "note":
            return (AnyView(ProjectWindow(document: noteDocument())), defaultSize)
        case "results-panel":
            return (AnyView(ProjectWindow(document: resultsPanelDocument())), defaultSize)
        case "figure-s03":
            return (AnyView(ProjectWindow(document: figureS03Document())), defaultSize)
        case "figure-inspector-figure":
            return (AnyView(figureInspectorSnapshotView(scope: .figure)), CGSize(width: 1080, height: 720))
        case "figure-inspector-axes":
            return (AnyView(figureInspectorSnapshotView(scope: .axes)), CGSize(width: 1080, height: 720))
        case "figure-inspector-series":
            return (AnyView(figureInspectorSnapshotView(scope: .series)), CGSize(width: 1080, height: 720))
        case "figure-inspector-text":
            return (AnyView(figureInspectorSnapshotView(scope: .text)), CGSize(width: 1080, height: 720))
        case "plot-gallery":
            return (AnyView(plotGallerySnapshotView()), CGSize(width: 320, height: 520))
        case "figure-two-axes":
            return (AnyView(ProjectWindow(document: figureTwoAxesDocument())), defaultSize)
        case "figure-panels":
            return (AnyView(ProjectWindow(document: figurePanelsDocument())), defaultSize)
        case "analysis-gauss": return (AnyView(analysisGaussSnapshotView()), CGSize(width: 1080, height: 720))
        case "analysis-custom-fit": return (AnyView(analysisCustomFitSnapshotView()), CGSize(width: 300, height: 620))
        case "analysis-multipeak": return (AnyView(analysisMultipeakSnapshotView()), CGSize(width: 300, height: 620))
        case "analysis-fft-filter": return (AnyView(analysisFFTFilterSnapshotView()), CGSize(width: 300, height: 620))
        case "results-fit-card": return (AnyView(resultsFitCardSnapshotView()), CGSize(width: 720, height: 220))
        default:
            return statisticsStudyScene(name) ?? preparationScene(name) ?? functionBarScene(name) ?? notebookScene(name) ?? figureDetailScene(name) ?? figureFitScene(name) ?? plot3DScene(name) ?? part4Scene(name) ?? diagnosticScene(name)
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
    public static func s03Document(showMetadata: Bool = false) -> DavisDocument {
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
        if showMetadata { addTableSnapshotMetadata(to: &state, table: table) }
        var workspace = WorkspaceState()
        workspace.panes = [
            WorkspaceState.Pane(tabs: [.table(table)], activeTab: .table(table))
        ]
        workspace.inspectorVisible = true
        workspace.inspectorTab = "Format"
        workspace.panelVisible = false
        let document = DavisDocument(state: state, workspace: workspace)
        document.workspace.selection = .table(table)
        let selected = showMetadata ? 2 : 1
        document.workspace.tableSelection = .columns([selected], active: selected)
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

    /// `import-sheet`: 4-column CSV with header and two unreadable cells
    /// tinted red in the preview and noted in the footer (M5 accept).
    public static func importSheetModel() -> ImportPreviewModel {
        let csv = """
            time,voltage,current,sample
            0.0,1.250,0.42,A1
            0.5,1.184,0.39,A2
            1.0,1.092,bad,A3
            1.5,0.985,0.34,A4
            2.0,0.871,0.31,A5
            2.5,0.764,0.28,A6
            3.0,0.658,0.25,A7
            3.5,0.573,0.22,A8
            4.0,-0.120,0.19,A9
            4.5,0.412,0.17,A10
            5.0,0.348,err,A11
            5.5,0.295,0.14,A12
            6.0,0.251,0.12,A13
            6.5,0.214,0.11,A14
            7.0,0.183,0.10,A15
            7.5,0.156,0.09,A16
            8.0,0.132,0.08,A17
            8.5,0.114,0.07,A18
            9.0,0.097,0.06,A19
            9.5,0.082,0.05,A20
            """
        let file = ImportFile(name: "measurements", data: Data(csv.utf8))
        return ImportPreviewModel(files: [file], hasTargetTable: true, useSavedDefaults: false)
    }

    /// `import-sheet-european`: semicolon-separated data with decimal commas
    /// auto-detected and noted in the footer (M5 accept).
    public static func europeanImportSheetModel() -> ImportPreviewModel {
        let csv = """
            Zeit;Spannung;Strom
            0,0;1,25;0,42
            0,5;1,18;0,39
            1,0;1,09;0,36
            1,5;0,98;0,34
            2,0;0,87;0,31
            2,5;0,76;0,28
            3,0;0,66;0,25
            3,5;0,57;0,22
            4,0;-0,12;0,19
            4,5;0,41;0,17
            """
        let file = ImportFile(name: "messungen", data: Data(csv.utf8))
        return ImportPreviewModel(files: [file], hasTargetTable: true, useSavedDefaults: false)
    }

    /// `matrix`: 6x6 matrix with coordinates [-1, 1] x [-1, 1], formula, and Format inspector.
    public static func matrixDocument() -> DavisDocument {
        var state = ProjectState()
        let matrixID = (try? state.addMatrix(name: "Matrix1", rows: 6, columns: 6)) ?? UUID()
        _ = try? state.setMatrixCoordinates(
            matrix: matrixID, xFrom: -1, xTo: 1, yFrom: -1, yTo: 1)
        _ = try? state.addDerivation(
            name: "Matrix1 formula",
            spec: .matrixFormula(
                MatrixFormulaSpec(matrix: matrixID, expression: "sin(x)*cos(y)")))
        DerivationEngine.update(&state)
        var workspace = WorkspaceState()
        workspace.panes = [
            WorkspaceState.Pane(tabs: [.matrix(matrixID)], activeTab: .matrix(matrixID))
        ]
        workspace.inspectorVisible = true
        workspace.inspectorTab = "Format"
        return DavisDocument(state: state, workspace: workspace)
    }

    /// `note`: plain-text lab note open in the note editor.
    public static func noteDocument() -> DavisDocument {
        var state = ProjectState()
        let noteID = (try? state.addNote(name: "Experiment Notes")) ?? UUID()
        _ = try? state.setNoteText(
            note: noteID,
            text: """
                Calibration run — 2026-11-26

                Sample: 100 ohm wire-wound reference resistor.
                Ambient temperature: 21.4 C.

                Observations:
                - Baseline drift stayed below 0.2 mV over 15 minutes.
                - Second sweep matches first within 0.05%.
                """)
        var workspace = WorkspaceState()
        workspace.panes = [
            WorkspaceState.Pane(tabs: [.note(noteID)], activeTab: .note(noteID))
        ]
        workspace.inspectorVisible = false
        return DavisDocument(state: state, workspace: workspace)
    }

    /// `results-panel`: table open above an expanded Results panel with fit,
    /// column statistics, and determinant cards (newest first).
    public static func resultsPanelDocument() -> DavisDocument {
        let doc = s03Document()
        let base = Date(timeIntervalSince1970: 1_764_150_000)
        let detCard = ResultCard(
            title: "Determinant of Matrix1",
            result: AnalysisResult(
                title: "Determinant",
                parameters: [ParameterResult(name: "det", value: -2.5, error: .nan)]),
            createdAt: base)
        let statsCard = ResultCard(
            title: "Column statistics of S03.y",
            result: AnalysisResult(
                title: "Column statistics of S03.y",
                parameters: [
                    ParameterResult(name: "mean", value: 5.18889, error: 0.69311),
                    ParameterResult(name: "sd", value: 2.07933, error: .nan),
                    ParameterResult(name: "median", value: 6.1, error: .nan),
                    ParameterResult(name: "sum", value: 46.7, error: .nan),
                ],
                statistics: ["n": 9, "min": 2, "max": 8.3]),
            createdAt: base.addingTimeInterval(120))
        let fitCard = ResultCard(
            title: "Gaussian fit of signal",
            result: AnalysisResult(
                title: "Gaussian fit of signal",
                parameters: [
                    ParameterResult(name: "y0", value: 0.102, error: 0.015),
                    ParameterResult(name: "A", value: 4.985, error: 0.082),
                    ParameterResult(name: "xc", value: 2.504, error: 0.011),
                    ParameterResult(name: "w", value: 0.803, error: 0.019),
                ],
                statistics: ["R2": 0.9994, "chi2PerDof": 0.0021, "n": 50]),
            createdAt: base.addingTimeInterval(300))
        _ = doc.project.perform("Seed results") { $0.results = [detCard, statsCard, fitCard] }
        doc.workspace.panelVisible = true; doc.workspace.panelHeight = 260; doc.workspace.inspectorVisible = false
        return doc
    }
}

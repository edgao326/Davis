import DavisCore
import DavisUI
import Foundation
import Testing

@Suite("MatrixAndResultsTests")
@MainActor
struct MatrixAndResultsTests {
    @Test func absentAndOutOfBoundsGridValuesStayEmpty() throws {
        var state = ProjectState()
        let table = try state.addTable(name: "Table", rows: 1, columns: 1)
        let matrix = try state.addMatrix(name: "Matrix", rows: 2, columns: 2)
        state.matrices[matrix]?.values = [42]
        let project = ProjectModel(state: state)
        let workspace = WorkspaceModel()
        let tableGrid = TableGridAdapter(tableID: table, project: project, workspace: workspace)
        let matrixGrid = MatrixGridAdapter(matrixID: matrix, project: project, workspace: workspace)
        #expect(tableGrid.text(row: -1, column: 0).isEmpty)
        #expect(tableGrid.editableText(row: -1, column: 0).isEmpty)
        #expect(matrixGrid.text(row: 0, column: 0) == "42")
        #expect(matrixGrid.text(row: 1, column: 1).isEmpty)
        #expect(matrixGrid.copyText(of: .all).isEmpty)
    }
    private func makeMatrixProject(rows: Int = 2, cols: Int = 2, values: [Double]? = nil)
        -> (UUID, ProjectModel, WorkspaceModel, MatrixGridAdapter)
    {
        var state = ProjectState()
        let id = (try? state.addMatrix(name: "M1", rows: rows, columns: cols))!
        if let values {
            for r in 0..<rows {
                for c in 0..<cols {
                    try? state.setMatrixCell(
                        matrix: id, row: r, column: c, value: values[r * cols + c])
                }
            }
        }
        let project = ProjectModel(state: state)
        let workspace = WorkspaceModel()
        let adapter = MatrixGridAdapter(matrixID: id, project: project, workspace: workspace)
        return (id, project, workspace, adapter)
    }

    @Test func matrixCellEditPasteAndUndo() {
        let (id, project, _, adapter) = makeMatrixProject(rows: 2, cols: 2, values: [1, 2, 3, 4])
        let grid = GridContainerView()
        grid.dataSource = adapter
        grid.delegate = adapter
        adapter.grid = grid

        #expect(adapter.isCompactHeader)
        #expect(!adapter.allowsAddColumn)
        #expect(adapter.header(0).name == "1")
        #expect(adapter.header(1).meta == "2")

        // Commit edit + undo.
        #expect(adapter.grid(grid, commit: "9.5", row: 0, column: 1))
        #expect(project.state.matrices[id]?.values[1] == 9.5)
        project.session.undo()
        #expect(project.state.matrices[id]?.values[1] == 2)

        // Non-numeric rejected.
        #expect(!adapter.grid(grid, commit: "abc", row: 0, column: 0))

        // Paste grows matrix.
        adapter.grid(grid, paste: [["10", "11"], ["12", "13"]], at: GridPoint(row: 1, column: 1))
        let grown = project.state.matrices[id]!
        #expect(grown.rows == 3)
        #expect(grown.columns == 3)
        #expect(grown.values[2 * 3 + 2] == 13)
    }

    @Test func matrixOperationsThroughAdapter() {
        // [[1, 2], [3, 4]] -> det = -2, inverse = [[-2, 1], [1.5, -0.5]]
        let (id, project, workspace, adapter) = makeMatrixProject(
            rows: 2, cols: 2, values: [1, 2, 3, 4])

        #expect(adapter.transpose())
        #expect(project.state.matrices[id]?.values == [1, 3, 2, 4])
        project.session.undo()
        #expect(project.state.matrices[id]?.values == [1, 2, 3, 4])

        #expect(adapter.mirrorHorizontally())
        #expect(project.state.matrices[id]?.values == [2, 1, 4, 3])
        project.session.undo()

        #expect(adapter.mirrorVertically())
        #expect(project.state.matrices[id]?.values == [3, 4, 1, 2])
        project.session.undo()

        #expect(adapter.determinant())
        #expect(workspace.panelVisible)
        #expect(project.state.results.count == 1)
        #expect(project.state.results[0].title == "Determinant of M1")
        #expect(abs((project.state.results[0].result.parameters.first?.value ?? 0) - (-2)) < 1e-12)

        #expect(adapter.invert())
        let inv = project.state.matrices[id]!.values
        #expect(abs(inv[0] - (-2)) < 1e-12)
        #expect(abs(inv[1] - 1) < 1e-12)
        #expect(abs(inv[2] - 1.5) < 1e-12)
        #expect(abs(inv[3] - (-0.5)) < 1e-12)

        let tableID = adapter.convertToTable()
        #expect(tableID != nil)
        #expect(project.state.tables[tableID!]?.columns.count == 2)
        #expect(project.state.tables[tableID!]?.rowCount == 2)
    }

    @Test func resultFormattersMatchLiteralStrings() {
        let card = ResultCard(
            title: "Gaussian fit of signal",
            result: AnalysisResult(
                title: "Gaussian fit of signal",
                parameters: [
                    ParameterResult(name: "y0", value: 0.1, error: 0.02),
                    ParameterResult(name: "A", value: 5, error: 0.1),
                    ParameterResult(name: "xc", value: -2.5, error: 0.05),
                    ParameterResult(name: "w", value: 0.8, error: .nan),
                ],
                statistics: ["R2": 0.999, "n": 25]))

        let expectedPlain = """
            Gaussian fit of signal
            y0 = 0.1 ± 0.02
            A = 5 ± 0.1
            xc = -2.5 ± 0.05
            w = 0.8
            R2 = 0.999, n = 25
            """
        #expect(ResultFormatter.plainText(card) == expectedPlain)

        let expectedMarkdown = """
            ### Gaussian fit of signal

            | Parameter | Value | Error |
            | --- | ---: | ---: |
            | y0 | 0.1 | 0.02 |
            | A | 5 | 0.1 |
            | xc | -2.5 | 0.05 |
            | w | 0.8 |  |

            R2 = 0.999 · n = 25
            """
        #expect(ResultFormatter.markdown(card) == expectedMarkdown)

        let expectedLatex = """
            % Gaussian fit of signal
            \\begin{tabular}{lrr}
            \\hline
            Parameter & Value & Error \\\\
            \\hline
            y0 & 0.1 & 0.02 \\\\
            A & 5 & 0.1 \\\\
            xc & -2.5 & 0.05 \\\\
            w & 0.8 &  \\\\
            \\hline
            \\end{tabular}
            """
        #expect(ResultFormatter.latex(card) == expectedLatex)
    }

    @Test func statisticsDerivationWritesResultCard() throws {
        var state = ProjectState()
        let tableID = try state.addTable(name: "T", rows: 4, columns: 1)
        try state.setValues(table: tableID, column: 0, values: [2, 4, 6, 8])
        let colID = state.tables[tableID]!.columns[0].id
        try state.addDerivation(
            name: "Column statistics",
            spec: .statistics(StatisticsSpec(table: tableID, columns: [colID], kind: .columns)))
        DerivationEngine.update(&state)
        #expect(state.results.count == 1)
        #expect(state.results[0].title == "Column statistics of T.A")
        #expect(state.results[0].result.parameters.first?.name == "mean")
        #expect(abs((state.results[0].result.parameters.first?.value ?? 0) - 5) < 1e-12)
    }
}

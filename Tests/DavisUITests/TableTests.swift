import DavisCore
import DavisNumerics
import Foundation
import Observation
import Testing

@testable import DavisUI

/// M4 accept: adapter edits go through the session and undo restores state;
/// SelectionStatistics on S03 `y` and status-bar text; paste grows the table.
@Suite struct TableEditorTests {
    private static func number(_ table: Table, _ column: Int, _ row: Int) -> Double {
        guard case .number(let values) = table.columns[column].values else {
            return .nan
        }
        return values[row]
    }

    private func makeAdapter(_ model: ProjectModel, _ table: UUID) -> TableGridAdapter {
        TableGridAdapter(
            tableID: table, project: model, workspace: WorkspaceModel())
    }

    private func modelWithTable() -> (ProjectModel, UUID) {
        let model = ProjectModel()
        var table: UUID!
        _ = model.perform("New Table") { state in
            table = try state.addTable(name: "Table1", rows: 3, columns: 2)
            try state.setColumnName(table: table, column: 0, name: "x")
            try state.setValues(table: table, column: 0, values: [1, 2, 3])
        }
        return (model, table)
    }

    @Test func onlyNonNumericTypesAppearInTableHeaders() throws {
        let (model, table) = modelWithTable()
        let adapter = makeAdapter(model, table)
        #expect(adapter.header(0).meta == "X")
        try model.perform("Change types") { state in
            try state.setColumnType(table: table, column: 0, type: "date")
            try state.setColumnType(table: table, column: 1, type: "text")
        }.get()
        #expect(adapter.header(0).meta == "X · Date")
        #expect(adapter.header(1).meta == "Y · Text")
    }

    @Test func cellEditCommitsAndUndoRestores() {
        let (model, table) = modelWithTable()
        let adapter = makeAdapter(model, table)
        let grid = GridContainerView(frame: .zero)
        #expect(adapter.grid(grid, commit: "42", row: 0, column: 0))
        #expect(Self.number(model.state.tables[table]!, 0, 0) == 42)
        model.session.undo()
        #expect(Self.number(model.state.tables[table]!, 0, 0) == 1)
    }

    @Test func pasteAtLastRowGrowsTable() {
        let (model, table) = modelWithTable()
        let adapter = makeAdapter(model, table)
        let grid = GridContainerView(frame: .zero)
        // Starting at row 2 (last): needs rows 2...4 → grows to 5 rows.
        adapter.grid(
            grid, paste: [["7", "8"], ["9", "10"], ["11", "12"]],
            at: GridPoint(row: 2, column: 0))
        #expect(model.state.tables[table]?.rowCount == 5)
        #expect(Self.number(model.state.tables[table]!, 0, 4) == 11)
        #expect(Self.number(model.state.tables[table]!, 1, 4) == 12)
    }

    @Test func csvPasteDetectsHeadersAndExpandsRowsAndColumns() throws {
        var state = ProjectState()
        let table = try state.addTable(name: "Table1", rows: 1, columns: 1)
        let model = ProjectModel(state: state)
        let adapter = makeAdapter(model, table)
        adapter.grid(GridContainerView(frame: .zero),
            paste: "Label,Value,Value\r\n\"a,b\",2,3\r\nc,4,5",
            at: GridPoint(row: 0, column: 0), transposed: false)
        let pasted = try #require(model.state.tables[table])
        #expect(pasted.rowCount == 2)
        #expect(pasted.columns.map(\.name) == ["Label", "Value", "Value 2"])
        #expect(pasted.columns[0].values == .text(["a,b", "c"]))
        #expect(pasted.columns[1].values == .number([2, 4]))
        model.session.undo()
        #expect(model.state.tables[table] == state.tables[table])
    }

    @Test func prepareCommandPinsSelectedRowsAndDoesNotEditBeforeApply() throws {
        var state = ProjectState()
        let first = try state.addTable(name: "First", rows: 3, columns: 2)
        let second = try state.addTable(name: "Second", rows: 3, columns: 2)
        try state.setValues(table: first, column: 0, values: [1, .nan, .nan])
        try state.mask(table: first, column: 0, rows: 2..<3)
        let project = ProjectModel(state: state)
        let workspace = WorkspaceModel()
        let context = CommandContext(project: project, workspace: workspace, window: nil)
        let registry = CommandRegistry.standard
        #expect(!CommandRegistry.run("table.prepare", registry: registry, context: context))
        workspace.open(.table(first), state: state)
        workspace.tableSelection = .rows([0, 1], active: 1)
        #expect(CommandRegistry.run("table.prepare", registry: registry, context: context))
        let request = try #require(workspace.sheetRequest)
        guard case .prepare(let selection) = request else { Issue.record("Expected preparation sheet"); return }
        workspace.open(.table(second), state: state)
        workspace.tableSelection = .all
        let preview = try selection.preview(in: project.state, rule: .missing)
        #expect(preview.table == first)
        #expect(preview.rows == IndexSet([0, 1]))
        #expect(preview.newMaskCount == 3)
        #expect(!project.canUndo)
        try project.perform("Prepare Data") { try $0.applyPreparation(preview) }.get()
        #expect(project.state.tables[first]?.columns[0].masked.contains(1) == true)
        #expect(project.state.tables[second] == state.tables[second])
        project.undo()
        #expect(project.state.tables[first] == state.tables[first])
    }

    @MainActor
    @Test func formulaChipsObserveColumnChangesWithoutChangingSelection() async throws {
        var state = ProjectState()
        let table = try state.addTable(name: "Table1", rows: 1, columns: 2)
        let model = ProjectModel(state: state)
        let workspace = WorkspaceModel()
        let editor = FormulaEditor(tableID: table, column: 0, workspace: workspace, project: model)
        let adapter = TableGridAdapter(tableID: table, project: model, workspace: workspace)

        #expect(editor.chipColumns.map(\.name) == ["A", "B"])
        try await confirmation("Adding C invalidates the formula editor") { changed in
            withObservationTracking { _ = editor.body } onChange: { changed() }
            try model.perform("Add Column") { state in
                _ = try state.addColumn(table: table)
            }.get()
        }
        #expect(editor.chipColumns.map(\.name) == ["A", "B", "C"])

        await confirmation("Pasting new headers invalidates the formula editor") { changed in
            withObservationTracking { _ = editor.body } onChange: { changed() }
            adapter.grid(
                GridContainerView(frame: .zero), paste: "Time\tSignal\tSigma\tExtra\n1\t2\t3\t4",
                at: GridPoint(row: 0, column: 0), transposed: false)
        }
        #expect(editor.chipColumns.map(\.name) == ["Time", "Signal", "Sigma", "Extra"])

        try await confirmation("Renaming Signal invalidates the formula editor") { changed in
            withObservationTracking { _ = editor.body } onChange: { changed() }
            try model.perform("Rename Column") { state in
                try state.setColumnName(table: table, column: 1, name: "Response")
            }.get()
        }
        #expect(editor.chipColumns.map(\.name) == ["Time", "Response", "Sigma", "Extra"])
    }

    @Test func deleteCellsPerformsClearCells() {
        let (model, table) = modelWithTable()
        let adapter = makeAdapter(model, table)
        adapter.gridDeleteSelection(GridContainerView(frame: .zero))
        #expect(Self.number(model.state.tables[table]!, 0, 0).isNaN)
    }

    @Test func destructiveResizeDetectsDataAndIsOneUndoStep() throws {
        let (model, table) = modelWithTable()
        let original = try #require(model.state.tables[table])
        #expect(TableResize.rows(2).discardsData(from: original))
        #expect(!TableResize.rows(3).discardsData(from: original))
        #expect(!TableResize.columns(1).discardsData(from: original))
        #expect(TableResize.columns(0).discardsData(from: original))
        try model.perform("Resize Table") { state in
            try TableResize.rows(0).apply(to: &state, table: table)
        }.get()
        #expect(model.state.tables[table]?.rowCount == 0)
        model.undo()
        #expect(model.state.tables[table] == original)
    }

    @Test func statisticsOnS03ColumnY() {
        let model = ProjectModel()
        var table: UUID!
        _ = model.perform("New Table") { state in
            table = try state.addTable(name: "Table1", rows: 9, columns: 4)
            try state.setValues(table: table, column: 1, values: ReferenceData.S03().y)
        }
        let stats = makeAdapter(model, table).statistics(
            of: .columns([1], active: 1))
        #expect(stats?.n == 9)
        #expect(abs((stats?.mean ?? 0) - 5.18889) < 0.001)
        #expect(abs((stats?.sd ?? 0) - 2.07933) < 0.001)
        #expect(stats?.min == 2)
        #expect(stats?.max == 8.3)
        #expect(abs((stats?.sum ?? 0) - 46.7) < 0.001)
        #expect(
            stats?.summary
                == "n 9   mean 5.189   sd 2.079   min 2   max 8.3   sum 46.7")
    }

    @Test func statisticsIgnoreMaskAndEmptyRows() {
        let model = ProjectModel()
        var table: UUID!
        _ = model.perform("New Table") { state in
            table = try state.addTable(name: "Table1", rows: 3, columns: 1)
            try state.setValues(table: table, column: 0, values: [1, .nan, 3])
            try state.mask(table: table, column: 0, rows: 2..<3)
        }
        let stats = makeAdapter(model, table).statistics(
            of: .columns([0], active: 0))
        #expect(stats?.n == 1)
        #expect(stats?.sum == 1)
    }

    @Test func statusStatisticsFollowTheSelectedRangeAndCurrentValues() throws {
        let model = ProjectModel()
        let workspace = WorkspaceModel()
        var table: UUID!
        _ = model.perform("New Table") { state in
            table = try state.addTable(name: "Table1", rows: 3, columns: 2)
            try state.setValues(table: table, column: 0, values: [1, .nan, 8])
            state.tables[table]?.columns[1].values = .text(["a", "b", "c"])
        }
        workspace.open(.table(table), state: model.state)
        let status = StatusBar(workspace: workspace, project: model)
        #expect(status.currentStatistics == nil)
        workspace.tableStatisticsSelections[table] = .cells(
            anchor: GridPoint(row: 0, column: 0), active: GridPoint(row: 1, column: 1))
        let stats = try #require(status.currentStatistics)
        #expect(stats.n == 1)
        #expect(stats.sum == 1)
        #expect(stats.summary(showing: [.count, .sum]) == "Count 1   Sum 1")
        #expect(stats.copyText(showing: [.count, .sum]) == "1\t1")

        _ = model.perform("Edit Cell") { state in
            try state.setValues(table: table, column: 0, values: [1, 2, 8])
        }
        #expect(status.currentStatistics?.n == 2)
        #expect(status.currentStatistics?.sum == 3)
    }

    @Test func copyTextOfSelectedColumns() {
        let (model, table) = modelWithTable()
        let text = makeAdapter(model, table).copyText(of: .columns([0], active: 0))
        #expect(text == "1\n2\n3")
    }
}

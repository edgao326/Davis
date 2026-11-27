import DavisCore
import DavisUI
import Foundation
import Testing

@Suite("FindReplace")
struct FindReplaceTests {

    private func makeProjectWithTableAndNote() throws -> (ProjectModel, UUID, UUID) {
        let project = ProjectModel()
        var tableID: UUID?
        var noteID: UUID?
        let result = project.perform("Setup") { state in
            let tid = try state.addTable(name: "Data", rows: 3, columns: 3)
            try state.setColumnType(table: tid, column: 2, type: "text")
            try state.setCell(table: tid, column: 0, row: 0, text: "10")
            try state.setCell(table: tid, column: 0, row: 1, text: "20")
            try state.setCell(table: tid, column: 0, row: 2, text: "10.5")
            try state.setCell(table: tid, column: 2, row: 0, text: "Alpha")
            try state.setCell(table: tid, column: 2, row: 1, text: "alpha peak")
            try state.setCell(table: tid, column: 2, row: 2, text: "Beta")
            tableID = tid

            let nid = try state.addNote(name: "Lab Notes")
            try state.setNoteText(
                note: nid,
                text: "Sample alpha ran at 20C.\nSecond Alpha run matched alpha baseline.")
            noteID = nid
        }
        try result.get()
        return (project, try #require(tableID), try #require(noteID))
    }

    @MainActor
    @Test("Finds matches in table with and without case sensitivity")
    func findInTable() throws {
        let (project, tableID, _) = try makeProjectWithTableAndNote()
        let table = try #require(project.state.tables[tableID])

        let ci = FindReplaceEngine.findInTable(table, query: "alpha", matchCase: false)
        #expect(ci == [TableMatch(row: 0, column: 2), TableMatch(row: 1, column: 2)])

        let cs = FindReplaceEngine.findInTable(table, query: "Alpha", matchCase: true)
        #expect(cs == [TableMatch(row: 0, column: 2)])

        let nums = FindReplaceEngine.findInTable(table, query: "10", matchCase: false)
        #expect(nums == [TableMatch(row: 0, column: 0), TableMatch(row: 2, column: 0)])
    }

    @MainActor
    @Test("Replaces single and all table cells with single-step undo")
    func replaceInTableAndUndo() throws {
        let (project, tableID, _) = try makeProjectWithTableAndNote()

        // Replace one numeric cell ("10" -> "30")
        var didReplace = false
        _ = project.perform("Replace") { state in
            didReplace = try FindReplaceEngine.replaceInTable(
                state: &state, tableID: tableID,
                match: TableMatch(row: 0, column: 0),
                query: "10", replacement: "30")
        }
        #expect(didReplace)
        #expect(FindReplaceEngine.cellString(project.state.tables[tableID]!, row: 0, column: 0) == "30")

        // Rejects non-numeric replacement in a numeric column
        var invalidReplaced = true
        _ = project.perform("Replace Invalid") { state in
            invalidReplaced = try FindReplaceEngine.replaceInTable(
                state: &state, tableID: tableID,
                match: TableMatch(row: 1, column: 0),
                query: "20", replacement: "not-a-number")
        }
        #expect(!invalidReplaced)

        // Replace all text matches in ONE undo step
        var count = 0
        _ = project.perform("Replace All") { state in
            count = try FindReplaceEngine.replaceAllInTable(
                state: &state, tableID: tableID,
                query: "alpha", replacement: "gamma", matchCase: false)
        }
        #expect(count == 2)
        #expect(FindReplaceEngine.cellString(project.state.tables[tableID]!, row: 0, column: 2) == "gamma")
        #expect(FindReplaceEngine.cellString(project.state.tables[tableID]!, row: 1, column: 2) == "gamma peak")

        // Single undo restores both cells
        project.session.undo()
        #expect(FindReplaceEngine.cellString(project.state.tables[tableID]!, row: 0, column: 2) == "Alpha")
        #expect(FindReplaceEngine.cellString(project.state.tables[tableID]!, row: 1, column: 2) == "alpha peak")
    }

    @MainActor
    @Test("Finds and replaces in notes with case sensitivity and single-step undo")
    func findAndReplaceInNote() throws {
        let (project, _, noteID) = try makeProjectWithTableAndNote()
        let original = try #require(project.state.notes[noteID]?.text)

        let ci = FindReplaceEngine.findInNote(original, query: "alpha", matchCase: false)
        #expect(ci.count == 3)

        let cs = FindReplaceEngine.findInNote(original, query: "Alpha", matchCase: true)
        #expect(cs.count == 1)

        // Replace one
        let once = FindReplaceEngine.replaceInNote(original, match: cs[0], replacement: "Omega")
        #expect(once.contains("Second Omega run"))
        #expect(once.contains("Sample alpha ran"))

        // Replace all in one undoable step
        let result = FindReplaceEngine.replaceAllInNote(
            original, query: "alpha", replacement: "delta", matchCase: false)
        #expect(result.count == 3)
        _ = project.perform("Replace All") { state in
            try state.setNoteText(note: noteID, text: result.text)
        }
        #expect(project.state.notes[noteID]?.text == result.text)
        #expect(FindReplaceEngine.findInNote(result.text, query: "alpha", matchCase: false).isEmpty)

        project.session.undo()
        #expect(project.state.notes[noteID]?.text == original)
    }

    @MainActor
    @Test("edit.find command enables for table and note, disables otherwise, and toggles bar")
    func findCommandAvailability() throws {
        let (project, tableID, noteID) = try makeProjectWithTableAndNote()
        let workspace = WorkspaceModel()
        let cmd = try #require(CommandRegistry.standard.command("edit.find"))

        // No active item -> disabled
        let emptyCtx = CommandContext(project: project, workspace: workspace, window: nil)
        if case .enabled = cmd.isEnabled(emptyCtx) {
            Issue.record("Expected edit.find disabled with no active item")
        }

        // Table active -> enabled and sets findBarVisible
        workspace.open(.table(tableID), state: project.state)
        let tableCtx = CommandContext(project: project, workspace: workspace, window: nil)
        #expect(cmd.isEnabled(tableCtx) == .enabled)
        cmd.run(tableCtx)
        #expect(workspace.findBarVisible)

        // Note active -> enabled
        workspace.findBarVisible = false
        workspace.open(.note(noteID), state: project.state)
        let noteCtx = CommandContext(project: project, workspace: workspace, window: nil)
        #expect(cmd.isEnabled(noteCtx) == .enabled)
        cmd.run(noteCtx)
        #expect(workspace.findBarVisible)
    }
}

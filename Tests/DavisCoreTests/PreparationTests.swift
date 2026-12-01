import Foundation
import Testing

@testable import DavisCore

@Test func preparationPreviewAndAtomicUndoPreserveExistingMasksAndValues() throws {
    var state = ProjectState()
    let id = try state.addTable(name: "Measurements", rows: 5, columns: 2)
    try state.setValues(table: id, column: 0, values: [.nan, .nan, 4, .nan, 10])
    try state.setValues(table: id, column: 1, values: [.nan, 3, .nan, 2, 3])
    try state.mask(table: id, column: 0, rows: 0..<1)
    try state.mask(table: id, column: 1, rows: 4..<5)
    let original = try #require(state.tables[id])
    let session = ProjectSession(state: state)
    let preview = try session.state.previewPreparation(
        table: id, columns: original.columns.map(\.id), rows: IndexSet([0, 1, 2, 4]), rule: .missing)
    #expect(preview.matchingRows == IndexSet([0, 1, 2]))
    #expect(preview.affectedRows == IndexSet([0, 1, 2]))
    #expect(preview.newMaskCount == 3)
    #expect(preview.columns[0].newMasks == IndexSet(integer: 1))
    #expect(session.state.tables[id] == original)
    #expect(!session.canUndo)

    try session.perform("Prepare Data") { try $0.applyPreparation(preview) }.get()
    let masked = try #require(session.state.tables[id])
    #expect(masked.columns.map(\.values) == original.columns.map(\.values))
    #expect(masked.columns[0].masked.contains(0))
    #expect(masked.columns[0].masked.contains(1))
    #expect(!masked.columns[0].masked.contains(3))
    #expect(masked.columns[1].masked.contains(0))
    #expect(masked.columns[1].masked.contains(2))
    #expect(masked.columns[1].masked.contains(4))
    session.undo()
    #expect(session.state.tables[id] == original)
    #expect(!session.canUndo)
    session.redo()
    #expect(session.state.tables[id] == masked)
}

@Test func inclusiveRangeRejectsInvalidBoundsAndStalePreview() throws {
    var state = ProjectState()
    let id = try state.addTable(name: "Measurements", rows: 5, columns: 1)
    try state.setValues(table: id, column: 0, values: [0, 1, 4, 5, .nan])
    let column = try #require(state.tables[id]?.columns.first?.id)
    let rows = IndexSet(integersIn: 0..<5)
    #expect(throws: EditError.self) {
        try state.previewPreparation(
            table: id, columns: [column], rows: rows, rule: .outsideRange(minimum: 4, maximum: 1))
    }
    let preview = try state.previewPreparation(
        table: id, columns: [column], rows: rows, rule: .outsideRange(minimum: 1, maximum: 4))
    #expect(preview.affectedRows == IndexSet([0, 3]))
    try state.setCell(table: id, column: 0, row: 0, text: "2")
    #expect(throws: EditError.self) { try state.applyPreparation(preview) }
    #expect(state.tables[id]?.columns[0].masked.ranges.isEmpty == true)
}

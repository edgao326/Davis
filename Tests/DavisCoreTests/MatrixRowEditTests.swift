import Foundation
import Testing

@testable import DavisCore

private func matrix(_ rows: Int, _ columns: Int) throws -> (ProjectState, UUID) {
    var p = ProjectState()
    let id = try p.addMatrix(name: "M", rows: rows, columns: columns)
    p.matrices[id]?.values = (0..<(rows * columns)).map(Double.init)
    return (p, id)
}

private func values(_ p: ProjectState, _ id: UUID) -> [String] {
    (p.matrices[id]?.values ?? []).map { $0.isNaN ? "-" : String(Int($0)) }
}

@Test func matrixInsertAndDeleteRows() throws {
    var (p, id) = try matrix(3, 2)
    try p.insertMatrixRows(matrix: id, at: 1, count: 2)
    #expect(p.matrices[id]?.rows == 5)
    #expect(p.matrices[id]?.yTo == 5)
    #expect(values(p, id) == ["0", "1", "-", "-", "-", "-", "2", "3", "4", "5"])
    try p.deleteMatrixRows(matrix: id, rows: IndexSet([1, 2, 4]))
    #expect(p.matrices[id]?.rows == 2)
    #expect(values(p, id) == ["0", "1", "2", "3"])
    #expect(throws: EditError.self) { try p.deleteMatrixRows(matrix: id, rows: IndexSet([0, 1])) }
    #expect(throws: EditError.self) { try p.insertMatrixRows(matrix: id, at: 9, count: 1) }
}

@Test func matrixInsertAndDeleteColumns() throws {
    var (p, id) = try matrix(2, 3)
    p.matrices[id]?.xFrom = 10
    p.matrices[id]?.xTo = 30
    try p.insertMatrixColumns(matrix: id, at: 3, count: 1)
    #expect(p.matrices[id]?.columns == 4)
    #expect(p.matrices[id]?.xTo == 30)
    #expect(values(p, id) == ["0", "1", "2", "-", "3", "4", "5", "-"])
    try p.deleteMatrixColumns(matrix: id, columns: IndexSet([0, 3]))
    #expect(p.matrices[id]?.columns == 2)
    #expect(values(p, id) == ["1", "2", "4", "5"])
    #expect(throws: EditError.self) { try p.deleteMatrixColumns(matrix: id, columns: IndexSet([0, 1])) }
}

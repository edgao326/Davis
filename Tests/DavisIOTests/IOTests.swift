import Foundation
import Testing

@testable import DavisCore
@testable import DavisIO

@Test func damagedDataCountsAreRejected() throws {
    #expect(CodecDataFiles.doubles(Data(repeating: 0, count: 8), count: .max) == nil)
    #expect(CodecDataFiles.doubles(Data(repeating: 0, count: 8), count: -1) == nil)
    #expect(CodecDataFiles.doubles(CodecDataFiles.doublesData([42]), count: 1) == [42])

    var state = ProjectState()
    let table = try state.addTable(name: "Table", rows: 2, columns: 1)
    state.tables[table]?.columns[0].values = .number([1])
    let damagedTable = try ProjectCodec.encode(state, workspace: WorkspaceState())
    #expect(throws: EditError.self) { try ProjectCodec.decode(damagedTable) }

    state = ProjectState()
    let matrix = try state.addMatrix(name: "Matrix", rows: 2, columns: 2)
    #expect(throws: EditError.self) { try state.setMatrixSize(matrix: matrix, rows: .max, columns: 2) }
    state.matrices[matrix]?.values = [1]
    let damagedMatrix = try ProjectCodec.encode(state, workspace: WorkspaceState())
    #expect(throws: DecodingError.self) { try ProjectCodec.decode(damagedMatrix) }
}

@Test func invalidLegacyDimensionsAreRejected() {
    #expect(throws: SciprjError.self) {
        try SciprjTableXML.parseTable(xml: "<table rows=\"1\"><column><row index=\"\(Int.max)\">1</row></column></table>")
    }
    #expect(throws: SciprjError.self) {
        try SciprjTableXML.parseMatrix(xml: "<matrix rows=\"\(Int.max)\" columns=\"2\"></matrix>")
    }
}

private func richState() throws -> ProjectState {
    var p = ProjectState()
    let t = try p.addTable(name: "T", rows: 3, columns: 3)
    p.tables[t]?.columns[0].values = .number([1, 2, 3])
    p.tables[t]?.columns[1].values = .text(["a", "b", "c"])
    p.tables[t]?.columns[2].values = .date([1_700_000_000, .nan, 1_700_000_200])
    let m = try p.addMatrix(name: "M", rows: 2, columns: 2)
    p.matrices[m]?.values = [1, 2, 3, 4]
    _ = try p.addFigure(name: "F")
    _ = try p.addNote(name: "N")
    guard let y = p.tables[t]?.columns[0].id else { throw EditError("x") }
    _ = try p.addDerivation(
        name: "g",
        spec: .fit(
            FitSpec(
                input: .init(table: t, x: y, y: y), model: .linear)))
    return p
}

@Test func projectCodecRoundTrip() throws {
    let state = try richState()
    var workspace = WorkspaceState()
    workspace.sidebarVisible = false
    let files = try ProjectCodec.encode(state, workspace: workspace)
    #expect(files["manifest.json"] != nil)
    #expect(files["project.json"] != nil)
    #expect(files["workspace.json"] != nil)
    // Data files: number and date columns are .f64, text is .json.
    let f64 = files.keys.filter { $0.hasSuffix(".f64") }
    let json = files.keys.filter { $0.hasPrefix("data/") && $0.hasSuffix(".json") }
    #expect(f64.count == 5)  // two columns + matrix + two fit outputs
    #expect(json.count == 1)
    // Raw little-endian doubles of the expected byte count.
    for key in f64 {
        #expect((files[key]?.count ?? 0) % 8 == 0)
    }
    let (decoded, ws, warnings) = try ProjectCodec.decode(files)
    #expect(warnings.isEmpty)
    #expect(decoded == state)
    #expect(ws == workspace)
}

@Test func projectCodecRefusesNewerVersion() throws {
    let state = try richState()
    var files = try ProjectCodec.encode(state, workspace: WorkspaceState())
    let manifest = try #require(files["manifest.json"])
    let text = String(decoding: manifest, as: UTF8.self)
        .replacingOccurrences(of: "\"version\":1", with: "\"version\":2")
    files["manifest.json"] = Data(text.utf8)
    #expect(throws: EditError.self) {
        try ProjectCodec.decode(files)
    }
    do {
        _ = try ProjectCodec.decode(files)
        Issue.record()
    } catch let error as EditError {
        #expect(error.message == "This project was saved by a newer version of Davis.")
    }
}

@Test func missingDataFileLeavesEmptyColumnAndWarns() throws {
    var p = ProjectState()
    let t = try p.addTable(name: "T", rows: 2, columns: 2)
    p.tables[t]?.columns[0].values = .number([1, 2])
    p.tables[t]?.columns[1].values = .number([3, 4])
    var files = try ProjectCodec.encode(p, workspace: WorkspaceState())
    let doomed = try #require(p.tables[t]?.columns[1].id)
    files.removeValue(forKey: "data/\(doomed.uuidString).f64")
    let (state, _, warnings) = try ProjectCodec.decode(files)
    #expect(warnings.count == 1)
    guard case .number(let a) = state.tables[t]?.columns[1].values else {
        Issue.record()
        return
    }
    #expect(a.allSatisfy { $0.isNaN })
}

@Test func writeAndReadDirectory() throws {
    let state = try richState()
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("davis-test-\(UUID().uuidString).davis")
    try ProjectCodec.write(state, workspace: WorkspaceState(), to: dir)
    let (decoded, _, warnings) = try ProjectCodec.read(from: dir)
    #expect(warnings.isEmpty)
    #expect(decoded == state)
    try? FileManager.default.removeItem(at: dir)
}

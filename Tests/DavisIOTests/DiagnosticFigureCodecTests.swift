import DavisCore
import DavisIO
import Foundation
import Testing

@Test func diagnosticFigureRoundTripsWithVersionTwoAndWithoutSavingVirtualColumns() throws {
    var state = ProjectState()
    let tid = try state.addTable(name: "Data", rows: 3, columns: 2)
    state.tables[tid]?.columns[0].values = .number([1, 5, 3])
    state.tables[tid]?.columns[1].values = .text(["A", "B", "A"])
    let columns = try #require(state.tables[tid]?.columns)
    let id = try state.addDiagnosticFigure(.groupedBox(
        table: tid, response: columns[0].id, group: columns[1].id, scope: .all))
    let files = try ProjectCodec.encode(state, workspace: WorkspaceState())
    let manifest = try #require(files["manifest.json"])
    let fields = try #require(JSONSerialization.jsonObject(with: manifest) as? [String: Any])
    #expect(fields["version"] as? Int == 2)
    #expect(files.keys.filter { $0.hasPrefix("data/") }.count == columns.count)
    let decoded = try ProjectCodec.decode(files).state
    #expect(decoded == state)
    let source = try #require(decoded.figures[id]?.diagnosticSource)
    #expect(try source.request.resolve(in: decoded).groupLabels == ["A", "B"])
}

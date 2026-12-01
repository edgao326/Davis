import DavisCore
import DavisIO
import Foundation
import Testing

@Test func notebookPackageRoundTripsProseLinksSnapshotsAndActiveTab() throws {
    var state = ProjectState()
    state.setNotebookTitle("Experiment")
    state.addNotebookProse(title: "Method Notes", text: "Keep the original measurements.")
    let figure = try state.addFigure(name: "Trend")
    try state.addNotebookSource(.figure(figure))
    let block = try #require(state.notebook?.blocks.last)
    let bytes = Data([137, 80, 78, 71])
    try state.freezeNotebookBlock(block.id, snapshot: .figure(png: bytes))
    try state.addNotebookSource(.figure(figure))
    var workspace = WorkspaceState()
    workspace.panes = [.init(tabs: [state.notebookNode], activeTab: state.notebookNode)]
    let files = try ProjectCodec.encode(state, workspace: workspace)
    let manifest = try #require(files["manifest.json"])
    let metadata = try #require(JSONSerialization.jsonObject(with: manifest) as? [String: Any])
    #expect(metadata["version"] as? Int == 2)
    let decoded = try ProjectCodec.decode(files)
    #expect(decoded.state == state)
    #expect(decoded.workspace == workspace)
    let empty = try ProjectCodec.decode(ProjectCodec.encode(ProjectState(), workspace: WorkspaceState()))
    #expect(empty.state.notebook == nil)
    let tabOnly = try ProjectCodec.decode(ProjectCodec.encode(
        stateWithoutNotebook(state), workspace: workspace))
    #expect(tabOnly.workspace.panes.first?.activeTab == tabOnly.state.notebookNode)
}

private func stateWithoutNotebook(_ original: ProjectState) -> ProjectState {
    var state = original
    state.notebook = nil
    return state
}

@Test func notebookPacketOnlyWritesSafeNamesAndNeverReplacesAnExistingFolder() throws {
    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at: root, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: root) }
    let report = root.appendingPathComponent("Report")
    for names in [["../escape.png"], ["/escape.png"], ["a/b.png"], ["a\\b.png"], [".hidden"], ["A.png", "a.png"]] {
        let assets = Dictionary(uniqueKeysWithValues: names.map { ($0, Data([1])) })
        #expect(throws: EditError.self) {
            try NotebookExportPacket(markdown: "# Report", assets: assets).write(to: report)
        }
        #expect(try fm.contentsOfDirectory(atPath: root.path).isEmpty)
    }
    let image = Data([1, 2, 3])
    let packet = NotebookExportPacket(markdown: "![Trend](figures/trend.png)", assets: ["trend.png": image])
    try packet.write(to: report)
    #expect(try String(contentsOf: report.appendingPathComponent("Report.md"), encoding: .utf8) == packet.markdown)
    #expect(try Data(contentsOf: report.appendingPathComponent("figures/trend.png")) == image)
    #expect(throws: (any Error).self) {
        try NotebookExportPacket(markdown: "Replacement", assets: [:]).write(to: report)
    }
    #expect(try String(contentsOf: report.appendingPathComponent("Report.md"), encoding: .utf8) == packet.markdown)
    #expect(try fm.contentsOfDirectory(atPath: root.path) == ["Report"])
    do {
        try packet.write(to: report)
        Issue.record("Export should refuse an existing folder")
    } catch {
        #expect(error.localizedDescription == "That export folder already exists. Choose a new folder name.")
    }
}

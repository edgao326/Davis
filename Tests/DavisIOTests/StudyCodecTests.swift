import DavisCore
import DavisIO
import Foundation
import Testing

private struct CodecStudyRunner: StudyRunner {
    static let method: StudyMethodID = "test.codec.summary"

    var methods: [StudyMethodDescriptor] {
        [.init(id: Self.method, question: .summarize, title: "Test Summary", roles: [
            .init(role: .response, label: "Response", kind: .numeric),
            .init(role: .group, label: "Group", kind: .categorical),
        ])]
    }

    func run(_ data: StudyData, method: StudyMethodID, settings: [String: StudySetting]) throws -> StudyResult {
        StudyResult(
            estimate: .init(label: "First", value: data.numeric[.response]?.first ?? 0),
            diagnostics: [.init(kind: "raw", series: ["rows": data.rows.map(Double.init), "values": [2, 6]])],
            counts: data.counts)
    }
}

@Test func readsBundledVersionOneDerivationUnchanged() throws {
    let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    let sample = repo.appendingPathComponent("Sources/DavisUI/Resources/Samples/statistics.davis")
    let (state, workspace, warnings) = try ProjectCodec.read(from: sample)
    let derivation = try #require(state.derivations.values.first)
    let card = try #require(state.results.first)
    #expect(warnings.isEmpty)
    #expect(derivation.runRevision == 0)
    #expect(!derivation.frozen)
    #expect(derivation.provenance == nil)
    #expect(card.result == derivation.result)
    #expect(card.result.study == nil)
    #expect(card.result.provenance == nil)
    let reencoded = try ProjectCodec.encode(state, workspace: workspace, savedDate: SampleBuilder.fixedDate)
    for (path, bytes) in reencoded {
        #expect(try Data(contentsOf: sample.appendingPathComponent(path)) == bytes, Comment(rawValue: path))
    }
}

@Test func studyProjectUsesVersionTwoAndRoundTripsByteForByte() throws {
    StudyRunnerRegistry.shared.register(CodecStudyRunner())
    var state = ProjectState()
    let table = try state.addTable(name: "Data", rows: 3, columns: 2)
    let ids = try #require(state.tables[table]?.columns.map(\.id))
    state.tables[table]?.columns[0].values = .number([2, 4, 6])
    state.tables[table]?.columns[1].values = .text(["x", "y", "x"])
    let study = StudySpec(
        question: .summarize, method: CodecStudyRunner.method,
        input: .init(table: table, roles: [.response: ids[0], .group: ids[1]],
                     scope: .rows(RowSet(ranges: [0..<1, 2..<3]))),
        settings: ["z": .integer(2), "c": .number(0.95), "a": .flag(true), "b": .choice("two-sided")])
    let id = try state.addDerivation(name: "Test Study", spec: .study(study))
    DerivationEngine.update(&state)
    try state.freeze(id)
    let card = try #require(state.results.first)
    let saved = try #require(card.createdAt)
    let date = Date(timeIntervalSince1970: saved.timeIntervalSince1970.rounded(.down))
    state.results[0].createdAt = date
    let files = try ProjectCodec.encode(state, workspace: WorkspaceState(), savedDate: date)
    let manifest = try #require(files["manifest.json"])
    let metadata = try #require(JSONSerialization.jsonObject(with: manifest) as? [String: Any])
    #expect(metadata["version"] as? Int == 2)
    #expect(metadata["app"] as? String == "Davis 2.0")
    let (decoded, workspace, warnings) = try ProjectCodec.decode(files)
    #expect(warnings.isEmpty)
    #expect(decoded == state)
    #expect(decoded.analysisState(of: id) == .frozen)
    #expect(decoded.results.first?.result.study?.counts.excluded == [.outOfScope: 1])
    #expect(try ProjectCodec.encode(decoded, workspace: workspace, savedDate: date) == files)
}

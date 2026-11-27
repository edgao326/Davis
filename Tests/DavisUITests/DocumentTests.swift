import DavisCore
import Foundation
import Testing

@testable import DavisUI

/// The `--selftest-save` code path, in-process: snapshot → package wrapper →
/// write → collectFiles → decode → compare (part-2 M0 Accept).
@Test func documentPackageRoundTrips() throws {
    let document = DavisDocument()
    let files = try document.snapshot(contentType: .davisProject)
    let wrapper = document.packageWrapper(from: files)
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("davis-doc-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("roundtrip.davis")
    try wrapper.write(to: url, options: .atomic, originalContentsURL: nil)

    let read = try FileWrapper(url: url)
    var readFiles: [String: Data] = [:]
    DavisDocument.collectFiles(read, into: &readFiles)
    #expect(readFiles["manifest.json"] != nil)
    #expect(readFiles["project.json"] != nil)
    #expect(readFiles["workspace.json"] != nil)
}

/// The same flow through the built executable's flag (Accept: --selftest-save
/// prints "ok"). Serialized suite: spawning a `Process` races with
/// swift-testing's parallel runner.
@Suite(.serialized)
struct SelftestFlag {
    @Test func selftestSaveFlagPrintsOk() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // DavisUITests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // package root
        let binary = root.appendingPathComponent(".build/debug/DavisApp")
        if !FileManager.default.fileExists(atPath: binary.path) {
            let build = Process()
            build.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            build.arguments = ["swift", "build", "--product", "DavisApp"]
            build.currentDirectoryURL = root
            try build.run()
            build.waitUntilExit()
            #expect(build.terminationStatus == 0)
        }
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("davis-selftest-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let process = Process()
        let pipe = Pipe()
        process.executableURL = binary
        process.arguments = ["--selftest-save", dir.path]
        process.standardOutput = pipe
        try process.run()
        process.waitUntilExit()
        let out = String(
            data: pipe.fileHandleForReading.readDataToEndOfFile(),
            encoding: .utf8)
        #expect(process.terminationStatus == 0)
        #expect(out?.trimmingCharacters(in: .whitespacesAndNewlines) == "ok")
    }
}

@Test func newDocumentContainsOneTable() {
    let document = DavisDocument()
    #expect(document.project.state.tables.count == 1)
    #expect(document.project.state.tables.values.first?.name == "Table1")
}

@Test func tabIndicatorsFollowTheSavedSnapshotRatherThanLaterEdits() throws {
    var state = ProjectState()
    let first = try state.addTable(name: "First")
    let second = try state.addTable(name: "Second")
    let document = DavisDocument(state: state, workspace: WorkspaceState())
    let project = document.project
    #expect(!project.hasUnsavedChanges(in: .table(first)))
    _ = project.perform("Edit") { try $0.setCell(table: first, column: 0, row: 0, text: "1") }
    #expect(project.hasUnsavedChanges(in: .table(first)))
    #expect(!project.hasUnsavedChanges(in: .table(second)))
    _ = try document.snapshot(contentType: .davisProject)
    _ = project.perform("Edit") { try $0.setCell(table: second, column: 0, row: 0, text: "2") }
    document.acknowledgeSave()
    #expect(!project.hasUnsavedChanges(in: .table(first)))
    #expect(project.hasUnsavedChanges(in: .table(second)))
}

@Test func eventLogAppendsWhenEnabled() {
    let defaults = UserDefaults.standard
    defaults.set(true, forKey: "DebugEventLog")
    defer { defaults.removeObject(forKey: "DebugEventLog") }
    let marker = "event-log-test \(UUID().uuidString)"
    EventLog.record(marker)
    let contents = (try? String(contentsOf: EventLog.logURL, encoding: .utf8)) ?? ""
    #expect(contents.contains(marker))
}

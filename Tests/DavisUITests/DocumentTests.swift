import AppKit
import DavisCore
import DavisIO
import Foundation
import class SwiftUI.NSHostingController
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

@Test(arguments: SampleCatalog.all.map(\.id) + SampleBuilder.tutorialVariantIDs)
func bundledSampleDecodesThroughDocumentReadPath(id: String) throws {
    let url = try #require(SampleCatalog.packageURL(for: id))
    let wrapper = try FileWrapper(url: url)
    var files: [String: Data] = [:]
    DavisDocument.collectFiles(wrapper, into: &files)
    let decoded = try ProjectCodec.decode(files)
    #expect(decoded.warnings.isEmpty)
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

@MainActor @Test func projectWindowReportsItsDesignMinimumToTheHost() {
    let document = DavisDocument()
    let host = NSHostingController(rootView: ProjectWindow(document: document))
    let minimum = host.sizeThatFits(in: .zero)

    #expect(minimum.width == DS.Size.windowMinWidth)
    #expect(minimum.height == DS.Size.windowMinHeight)
}

@MainActor @Test func loadedProjectWindowLaysOutWithChangingPanes() throws {
    StandInEditors.register()
    let url = try #require(SampleCatalog.packageURL(for: "matrix-contour"))
    let decoded = try ProjectCodec.read(from: url)
    var savedWorkspace = decoded.workspace
    savedWorkspace.inspectorVisible = true
    savedWorkspace.panelVisible = true
    let document = DavisDocument(state: decoded.state, workspace: savedWorkspace)
    let workspace = document.workspace
    #expect(workspace.splitVisible)

    let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: DS.Size.windowMinWidth, height: DS.Size.windowMinHeight),
        styleMask: [.titled, .resizable], backing: .buffered, defer: false)
    let host = NSHostingController(rootView: ProjectWindow(document: document))
    window.contentViewController = host
    window.layoutIfNeeded()
    host.view.layoutSubtreeIfNeeded()

    let matrix = try #require(decoded.state.matrices.keys.first)
    workspace.open(.matrix(matrix), state: document.project.state)
    workspace.panelVisible = false
    window.layoutIfNeeded()
    host.view.layoutSubtreeIfNeeded()
    #expect(workspace.activeItem == .matrix(matrix))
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

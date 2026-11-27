import DavisCore
import DavisIO
import Foundation
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    public static let davisProject = UTType(exportedAs: "com.example.davis.project")
    public static let sciprjProject = UTType(importedAs: "org.scidavis.project")
}

/// One `.davis` package on disk: a `ProjectState` plus its `WorkspaceState`
/// (architecture §9.1, §12). The document owns the session.
public final class DavisDocument: ReferenceFileDocument {
    public static var readableContentTypes: [UTType] { [.davisProject, .sciprjProject] }
    public static var writableContentTypes: [UTType] { [.davisProject] }

    public let project: ProjectModel
    public let workspace: WorkspaceModel
    /// The window showing this document; commands act on it.
    public weak var window: NSWindow?
    private var lastSnapshot: ProjectState?
    /// Set when opened via Welcome ▸ Import Data… so `ProjectWindow` opens the import sheet.
    public var pendingImportSheet: Bool = false
    /// Set when opened via File ▸ Open… on CSV/TSV/TXT/DAT files with no open window.
    public var pendingImportURLs: [URL] = []
    /// Set when opened via Welcome ▸ Learn or Help ▸ Tutorials to start the guide bar.
    public var activeTutorialID: String?

    /// A new document holds one table named "Table1" (brief M0), or honours a pending
    /// `LaunchRequest` from the Welcome window / File ▸ Open Sample / Help ▸ Tutorials.
    public convenience init() {
        let req = LaunchCoordinator.shared.consumeRequest()
        self.init(request: req)
    }

    public init(request: LaunchRequest?) {
        switch request {
        case .sample(let id):
            if let loaded = Self.loadSamplePackage(id: id) {
                project = ProjectModel(state: loaded.state)
                let model = WorkspaceModel(state: loaded.workspace)
                model.pruneTabs(state: loaded.state)
                workspace = model
                observeProject()
                return
            }
        case .tutorial(let id):
            activeTutorialID = id
            if let summary = TutorialSummaries.all.first(where: { $0.id == id }),
                let starter = summary.sampleStarterID,
                let loaded = Self.loadSamplePackage(id: starter)
            {
                project = ProjectModel(state: loaded.state)
                let model = WorkspaceModel(state: loaded.workspace)
                model.pruneTabs(state: loaded.state)
                workspace = model
                observeProject()
                return
            }
        case .legacyProject(let url):
            if let (loadedState, _) = try? SciprjReader.read(url: url) {
                project = ProjectModel(state: loadedState)
                let model = WorkspaceModel()
                if let firstFig = loadedState.figures.keys.first {
                    model.open(.figure(firstFig), state: loadedState)
                } else if let firstTbl = loadedState.tables.keys.first {
                    model.open(.table(firstTbl), state: loadedState)
                }
                workspace = model
                observeProject()
                return
            }
        case .importData:
            pendingImportSheet = true
        case .importDataURLs(let urls):
            pendingImportURLs = urls
        case .empty, .none:
            break
        }
        var state = ProjectState()
        _ = try? state.addTable(name: "Table1")
        project = ProjectModel(state: state)
        workspace = WorkspaceModel()
        observeProject()
    }

    private static func loadSamplePackage(id: String) -> (state: ProjectState, workspace: WorkspaceState)? {
        if let url = SampleCatalog.packageURL(for: id),
            let decoded = try? ProjectCodec.read(from: url)
        {
            return (decoded.state, decoded.workspace)
        }
        return SampleBuilder.build(id: id)
    }

    public init(state: ProjectState, workspace: WorkspaceState) {
        project = ProjectModel(state: state)
        let model = WorkspaceModel(state: workspace)
        model.pruneTabs(state: state)
        self.workspace = model
        observeProject()
    }

    private func observeProject() {
        project.onChange = { [weak self] in
            guard let self else { return }
            self.objectWillChange.send()
            (self.window?.windowController?.document as? NSDocument)?.updateChangeCount(.changeDone)
        }
    }

    public func acknowledgeSave() {
        guard let lastSnapshot else { return }
        project.markSaved(lastSnapshot)
        self.lastSnapshot = nil
    }

    public typealias Snapshot = [String: Data]

    public convenience required init(configuration: ReadConfiguration) throws {
        let lower = (configuration.file.preferredFilename ?? "").lowercased()
        if configuration.contentType == .sciprjProject
            || lower.hasSuffix(".sciprj")
            || lower.hasSuffix(".sciprj.gz")
        {
            guard let data = configuration.file.regularFileContents else {
                throw CocoaError(.coderReadCorrupt)
            }
            let tmp = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString + (lower.hasSuffix(".gz") ? ".sciprj.gz" : ".sciprj"))
            try data.write(to: tmp)
            defer { try? FileManager.default.removeItem(at: tmp) }
            let (loadedState, _) = try SciprjReader.read(url: tmp)
            let model = WorkspaceModel()
            if let firstFig = loadedState.figures.keys.first {
                model.open(.figure(firstFig), state: loadedState)
            } else if let firstTbl = loadedState.tables.keys.first {
                model.open(.table(firstTbl), state: loadedState)
            }
            self.init(state: loadedState, workspace: model.workspaceState())
            return
        }
        var files: [String: Data] = [:]
        Self.collectFiles(configuration.file, into: &files)
        guard !files.isEmpty else {
            throw CocoaError(.coderReadCorrupt)
        }
        let decoded = try ProjectCodec.decode(files)
        self.init(state: decoded.state, workspace: decoded.workspace)
        let name = Self.baseName(configuration.file.preferredFilename)
        EventLog.record("opened \(name) tables=\(decoded.state.tables.count)")
    }

    /// Every regular file of the package, keyed by its relative path
    /// (`data/<uuid>.f64` included). Also used by `--selftest-save`.
    public static func collectFiles(
        _ wrapper: FileWrapper,
        into files: inout [String: Data],
        prefix: String = ""
    ) {
        if wrapper.isRegularFile, let name = wrapper.filename {
            if let data = wrapper.regularFileContents {
                files[prefix + name] = data
            }
            return
        }
        guard wrapper.isDirectory else { return }
        for (name, child) in wrapper.fileWrappers ?? [:] {
            // Only directories extend the prefix; the leaf's own filename is
            // added inside the regular-file branch.
            let childPrefix = child.isDirectory ? prefix + name + "/" : prefix
            collectFiles(child, into: &files, prefix: childPrefix)
        }
    }

    public func snapshot(contentType: UTType) throws -> Snapshot {
        let state = project.state
        let files = try ProjectCodec.encode(state, workspace: workspace.workspaceState())
        lastSnapshot = state
        return files
    }

    /// Builds the `.davis` directory wrapper from snapshot files. Factored
    /// out because `FileDocumentWriteConfiguration` has no public init —
    /// `--selftest-save` calls this directly.
    public func packageWrapper(from files: [String: Data]) -> FileWrapper {
        var children: [String: FileWrapper] = [:]
        var dataFiles: [String: FileWrapper] = [:]
        for (path, data) in files {
            let wrapper = FileWrapper(regularFileWithContents: data)
            if path.hasPrefix("data/") {
                dataFiles[String(path.dropFirst(5))] = wrapper
            } else {
                children[path] = wrapper
            }
        }
        if !dataFiles.isEmpty {
            children["data"] = FileWrapper(directoryWithFileWrappers: dataFiles)
        }
        return FileWrapper(directoryWithFileWrappers: children)
    }

    public func fileWrapper(
        snapshot files: Snapshot,
        configuration: WriteConfiguration
    ) throws -> FileWrapper {
        EventLog.record("saved \(Self.baseName(configuration.existingFile?.preferredFilename))")
        return packageWrapper(from: files)
    }

    /// Package display name without the `.davis` extension.
    static func baseName(_ preferred: String?) -> String {
        guard let preferred, !preferred.isEmpty else { return "untitled" }
        return (preferred as NSString).deletingPathExtension
    }
}

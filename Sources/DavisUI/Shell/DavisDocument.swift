import DavisCore
import DavisIO
import Foundation
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    public static let davisProject = UTType(exportedAs: "com.example.davis.project")
}

/// One `.davis` package on disk: a `ProjectState` plus its `WorkspaceState`
/// (architecture §9.1, §12). The document owns the session.
public final class DavisDocument: ReferenceFileDocument {
    public static var readableContentTypes: [UTType] { [.davisProject] }
    public static var writableContentTypes: [UTType] { [.davisProject] }

    public let project: ProjectModel
    public let workspace: WorkspaceModel
    /// The window showing this document; commands act on it.
    public weak var window: NSWindow?

    /// A new document holds one table named "Table1" (brief M0).
    public init() {
        var state = ProjectState()
        _ = try? state.addTable(name: "Table1", rows: 30, columns: 2)
        project = ProjectModel(state: state)
        workspace = WorkspaceModel()
    }

    public init(state: ProjectState, workspace: WorkspaceState) {
        project = ProjectModel(state: state)
        let model = WorkspaceModel(state: workspace)
        model.pruneTabs(state: state)
        self.workspace = model
    }

    public typealias Snapshot = [String: Data]

    public convenience required init(configuration: ReadConfiguration) throws {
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
        (try? ProjectCodec.encode(project.state, workspace: workspace.workspaceState())) ?? [:]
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

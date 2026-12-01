import DavisCore
import Foundation

/// Reads and writes `.davis` document packages (architecture §9.1):
/// manifest.json, project.json (column/matrix values replaced by
/// {"kind","file","count"} references), workspace.json and data/<uuid> files
/// holding raw little-endian doubles or JSON string arrays.
///
/// The references are produced directly by `Column`/`Matrix` encoding when the
/// encoder's `userInfo` carries a `CodecDataFiles` box under
/// `DavisCodecContext.filesKey`, so no post-processing pass is needed.
public enum ProjectCodec {
    struct Manifest: Codable {
        var format = "davis-project"
        var version = 1
        var app = "Davis 1.0"
        var saved: String
    }

    public static func encode(
        _ state: ProjectState,
        workspace: WorkspaceState,
        savedDate: Date = Date()
    ) throws -> [String: Data] {
        var files: [String: Data] = [:]
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let hasNotebookTab = workspace.panes.contains { pane in
            (pane.tabs + [pane.activeTab].compactMap { $0 }).contains {
                if case .notebook = $0 { return true }
                return false
            }
        }
        let hasDiagnosticFigure = state.figures.values.contains { $0.diagnosticSource != nil }
        let requiresV2 = state.notebook != nil || hasNotebookTab || hasDiagnosticFigure || state.derivations.values.contains {
            if case .study = $0.spec { return true }
            return false
        }
        let manifest = Manifest(
            version: requiresV2 ? 2 : 1, app: requiresV2 ? "Davis 2.0" : "Davis 1.0",
            saved: ISO8601DateFormatter().string(from: savedDate))
        files["manifest.json"] = try encoder.encode(manifest)
        files["workspace.json"] = try encoder.encode(workspace)
        let box = CodecDataFiles()
        if let key = DavisCodecContext.filesKey {
            encoder.userInfo[key] = box
        }
        files["project.json"] = try encoder.encode(state)
        files.merge(box.files) { _, new in new }
        return files
    }

    public static func decode(_ files: [String: Data]) throws
        -> (state: ProjectState, workspace: WorkspaceState, warnings: [String])
    {
        guard let manifestData = files["manifest.json"],
            let manifest = try? JSONDecoder().decode(Manifest.self, from: manifestData)
        else {
            throw EditError("This is not a Davis project.")
        }
        guard manifest.version <= 2 else {
            throw EditError("This project was saved by a newer version of Davis.")
        }
        guard let projectData = files["project.json"] else {
            throw EditError("The project file is damaged.")
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let box = CodecDataFiles(files: files)
        if let key = DavisCodecContext.filesKey {
            decoder.userInfo[key] = box
        }
        let state = try decoder.decode(ProjectState.self, from: projectData)
        guard state.tables.values.allSatisfy({ table in
            table.rowCount >= 0 && table.columns.allSatisfy { $0.values.count == table.rowCount }
        }) else {
            throw EditError("Table data does not match its row count.")
        }
        var workspace = WorkspaceState()
        if let data = files["workspace.json"] {
            workspace = (try? decoder.decode(WorkspaceState.self, from: data)) ?? workspace
        }
        return (state, workspace, box.warnings)
    }

    // MARK: - Directory helpers

    public static func write(
        _ state: ProjectState, workspace: WorkspaceState,
        to url: URL,
        savedDate: Date = Date()
    ) throws {
        let files = try encode(state, workspace: workspace, savedDate: savedDate)
        let fm = FileManager.default
        try fm.createDirectory(
            at: url.appendingPathComponent("data"),
            withIntermediateDirectories: true)
        for (path, data) in files {
            try data.write(to: url.appendingPathComponent(path))
        }
    }

    public static func read(from url: URL) throws
        -> (state: ProjectState, workspace: WorkspaceState, warnings: [String])
    {
        var files: [String: Data] = [:]
        for name in ["manifest.json", "project.json", "workspace.json"] {
            let url = url.appendingPathComponent(name)
            if let data = try? Data(contentsOf: url) { files[name] = data }
        }
        let dataDir = url.appendingPathComponent("data")
        for name in (try? FileManager.default.contentsOfDirectory(atPath: dataDir.path)) ?? [] {
            let file = dataDir.appendingPathComponent(name)
            if let data = try? Data(contentsOf: file) {
                files["data/\(name)"] = data
            }
        }
        return try decode(files)
    }
}

import DavisCore
import Foundation

public struct NotebookExportPacket {
    public let markdown: String
    public let assets: [String: Data]

    public init(markdown: String, assets: [String: Data]) {
        self.markdown = markdown
        self.assets = assets
    }

    public func write(to destination: URL) throws {
        var names = Set<String>()
        for (name, data) in assets {
            guard !name.hasPrefix("."), !name.contains(".."), !name.isEmpty,
                name.utf8.allSatisfy(Self.isAssetCharacter),
                names.insert(name.lowercased()).inserted, !data.isEmpty
            else { throw EditError("The notebook contains an invalid or duplicate figure asset name.") }
        }

        let fm = FileManager.default
        let destinationExists = EditError("That export folder already exists. Choose a new folder name.")
        guard !fm.fileExists(atPath: destination.path) else { throw destinationExists }
        let staging = destination.deletingLastPathComponent().appendingPathComponent(
            ".davis-notebook-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: staging) }
        try Data(markdown.utf8).write(to: staging.appendingPathComponent("Report.md"))
        if !assets.isEmpty {
            let folder = staging.appendingPathComponent("figures", isDirectory: true)
            try fm.createDirectory(at: folder, withIntermediateDirectories: false)
            for (name, bytes) in assets { try bytes.write(to: folder.appendingPathComponent(name)) }
        }
        do {
            try fm.moveItem(at: staging, to: destination)
        } catch let error as CocoaError where error.code == .fileWriteFileExists {
            throw destinationExists
        }
    }

    private static func isAssetCharacter(_ ascii: UInt8) -> Bool {
        (65...90).contains(ascii) || (97...122).contains(ascii) || (48...57).contains(ascii)
            || ascii == 45 || ascii == 46 || ascii == 95
    }
}

import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    public static let spikeProject = UTType(exportedAs: "org.example.spike.project")
}

public final class SpikeDocument: ReferenceFileDocument {
    public static var readableContentTypes: [UTType] { [.spikeProject] }
    public static var writableContentTypes: [UTType] { [.spikeProject] }

    public var title: String
    public var notes: String

    public init(title: String = "Untitled", notes: String = "") {
        self.title = title
        self.notes = notes
    }

    public convenience required init(configuration: ReadConfiguration) throws {
        guard let project = configuration.file.fileWrappers?["project.json"],
              let data = project.regularFileContents,
              let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            self.init()
            return
        }
        self.init(
            title: obj["title"] as? String ?? "Untitled",
            notes: obj["notes"] as? String ?? ""
        )
    }

    public func snapshot(contentType: UTType) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data())
    }

    public func fileWrapper(
        snapshot: FileWrapper,
        configuration: WriteConfiguration
    ) throws -> FileWrapper {
        let obj: [String: Any] = ["title": title, "notes": notes]
        let data = try JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys])
        let wrapper = FileWrapper(directoryWithFileWrappers: [
            "project.json": FileWrapper(regularFileWithContents: data),
        ])
        return wrapper
    }
}

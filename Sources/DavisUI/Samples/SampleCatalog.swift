import DavisCore
import Foundation

public struct SampleEntry: Equatable, Identifiable {
    public let id: String
    public let title: String
    public let tag: String
    public let summary: String
    public let packageURL: URL?
    public let thumbnailURL: URL?

    public init(
        id: String, title: String, tag: String, summary: String,
        packageURL: URL?, thumbnailURL: URL?
    ) {
        self.id = id
        self.title = title
        self.tag = tag
        self.summary = summary
        self.packageURL = packageURL
        self.thumbnailURL = thumbnailURL
    }
}

public enum SampleCatalog {
    public static var all: [SampleEntry] {
        SampleBuilder.allDescriptors.map { desc in
            let pkg = packageURL(for: desc.id)
            let thumb = pkg?.appendingPathComponent("preview.png")
            return SampleEntry(
                id: desc.id,
                title: desc.title,
                tag: desc.tag,
                summary: desc.summary,
                packageURL: pkg,
                thumbnailURL: thumb)
        }
    }

    public static func entry(id: String) -> SampleEntry? {
        all.first(where: { $0.id == id })
    }

    public static func packageURL(for id: String) -> URL? {
        Resources.bundle.url(
            forResource: id, withExtension: "davis", subdirectory: "Resources/Samples")
            ?? Resources.bundle.url(
                forResource: id, withExtension: "davis", subdirectory: "Samples")
    }

    public static func sampleDataURL(named filename: String) -> URL? {
        let name = (filename as NSString).deletingPathExtension
        let ext = (filename as NSString).pathExtension
        return Resources.bundle.url(
            forResource: name, withExtension: ext, subdirectory: "Resources/SampleData")
            ?? Resources.bundle.url(
                forResource: name, withExtension: ext, subdirectory: "SampleData")
    }
}

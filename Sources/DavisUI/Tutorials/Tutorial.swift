import Foundation

/// A single guided tutorial loaded from `Resources/Tutorials/<id>.json`
/// (docs/04-instruction-and-samples.md §3).
public struct Tutorial: Codable, Equatable, Identifiable {
    public let id: String
    public let title: String
    public let summary: String
    public let minutes: Int
    public let startSample: String?
    public let steps: [TutorialStep]
}

public struct TutorialStep: Codable, Equatable, Identifiable {
    public let id: Int
    public let instruction: String
    public let detail: String
    public let check: TutorialCheckSpec
    public let perform: String?
}

public struct TutorialCheckSpec: Codable, Equatable {
    public let kind: String
    public let arg: String?
    public let count: Int?
    public let columns: Int?

    public init(kind: String, arg: String? = nil, count: Int? = nil, columns: Int? = nil) {
        self.kind = kind
        self.arg = arg
        self.count = count
        self.columns = columns
    }
}

public enum TutorialCatalog {
    public static let orderedIDs = [
        "first-plot", "import-data", "plot-function",
        "fit-curve", "clean-signal", "export-publication",
        "lab-report",
    ]

    public static let all: [Tutorial] = orderedIDs.compactMap { load(id: $0) }

    public static func tutorial(id: String) -> Tutorial? {
        all.first { $0.id == id }
    }

    public static func load(id: String) -> Tutorial? {
        let url =
            Resources.bundle.url(forResource: id, withExtension: "json", subdirectory: "Tutorials")
            ?? Resources.bundle.url(
                forResource: id, withExtension: "json", subdirectory: "Resources/Tutorials")
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Tutorial.self, from: data)
    }
}

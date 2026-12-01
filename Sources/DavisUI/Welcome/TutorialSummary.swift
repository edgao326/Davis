import Foundation

/// Summary metadata for the interactive tutorials (docs/04-instruction-and-samples.md §3).
public struct TutorialSummary: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let minutes: Int
    public let sampleStarterID: String?

    public var detailLine: String { "\(subtitle) · \(minutes) min" }
}

/// Persists tutorial completion marks in `UserDefaults`.
@Observable
public final class TutorialProgress {
    public static let shared = TutorialProgress()
    private let key = "davis.tutorials.completed"
    private let defaults: UserDefaults
    public private(set) var completedIDs: Set<String>

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.stringArray(forKey: key) ?? []
        self.completedIDs = Set(saved)
    }

    public func isCompleted(_ id: String) -> Bool {
        completedIDs.contains(id)
    }

    public func markCompleted(_ id: String) {
        completedIDs.insert(id)
        defaults.set(Array(completedIDs).sorted(), forKey: key)
    }

    public func reset() {
        completedIDs.removeAll()
        defaults.removeObject(forKey: key)
    }
}

public enum TutorialSummaries {
    public static let all: [TutorialSummary] = [
        TutorialSummary(
            id: "first-plot",
            title: String(localized: "Your first plot"),
            subtitle: String(localized: "Enter a few values and plot them"),
            minutes: 5,
            sampleStarterID: nil),
        TutorialSummary(
            id: "import-data",
            title: String(localized: "Import a data file"),
            subtitle: String(localized: "Bring in a text file and check what was read"),
            minutes: 5,
            sampleStarterID: nil),
        TutorialSummary(
            id: "plot-function",
            title: String(localized: "Plot a function"),
            subtitle: String(localized: "Draw y = f(x) and fill a column from a formula"),
            minutes: 5,
            sampleStarterID: nil),
        TutorialSummary(
            id: "fit-curve",
            title: String(localized: "Fit a curve"),
            subtitle: String(localized: "Fit a polynomial to data with error bars"),
            minutes: 8,
            sampleStarterID: "fit-error-bars-table"),
        TutorialSummary(
            id: "clean-signal",
            title: String(localized: "Clean a noisy signal"),
            subtitle: String(localized: "Find the frequencies, filter, and smooth"),
            minutes: 8,
            sampleStarterID: "signal-processing-table"),
        TutorialSummary(
            id: "export-publication",
            title: String(localized: "Export for publication"),
            subtitle: String(localized: "Set the size, check the fonts, save a PDF"),
            minutes: 5,
            sampleStarterID: "two-y-axes"),
        TutorialSummary(
            id: "lab-report",
            title: String(localized: "From measurements to a report"),
            subtitle: String(localized: "Import a cooling lab, fit it, and write a supported conclusion"),
            minutes: 15,
            sampleStarterID: nil),
    ]
}

import DavisCore
import Foundation
import Testing

@testable import DavisUI

@Suite("WelcomeTests")
struct WelcomeTests {
    @Test func welcomeUsesPackagedVersionWithADevelopmentFallback() {
        #expect(WelcomeView.displayVersion(bundleInfo: ["CFBundleShortVersionString": "2.1.3"]) == "2.1.3")
        #expect(WelcomeView.displayVersion(bundleInfo: nil) == "2.0")
    }

    @Test func openingSampleProducesUntitledCopyWithTablesAndFigures() {
        let doc = DavisDocument(request: .sample("fit-error-bars"))
        #expect(doc.project.state.tables.count >= 1)
        #expect(doc.project.state.figures.count >= 1)
        #expect(doc.project.state.notes.count >= 1)
        #expect(doc.window == nil)
        // Mutating the opened sample never modifies the bundled resource.
        let before = try? Data(
            contentsOf: SampleCatalog.packageURL(for: "fit-error-bars")!
                .appendingPathComponent("project.json"))
        _ = doc.project.perform("Add Note") { state in
            _ = try state.addNote(name: "Scratch")
        }
        let after = try? Data(
            contentsOf: SampleCatalog.packageURL(for: "fit-error-bars")!
                .appendingPathComponent("project.json"))
        #expect(before != nil && before == after)
    }

    @Test func sampleCatalogListsAllTenWithThumbnails() {
        #expect(SampleCatalog.all.count == 11)
        for entry in SampleCatalog.all {
            #expect(entry.packageURL != nil, Comment(rawValue: entry.id))
            #expect(entry.thumbnailURL != nil, Comment(rawValue: entry.id))
        }
    }

    @Test func tutorialProgressPersistsAcrossInstances() {
        let suiteName = "davis.test.tutorialProgress.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let p1 = TutorialProgress(defaults: defaults)
        #expect(!p1.isCompleted("first-plot"))
        p1.markCompleted("first-plot")
        #expect(p1.isCompleted("first-plot"))

        let p2 = TutorialProgress(defaults: defaults)
        #expect(p2.isCompleted("first-plot"))
        #expect(!p2.isCompleted("fit-curve"))
    }

    @Test @MainActor func launchCoordinatorConsumesRequestOnce() {
        let coord = LaunchCoordinator()
        coord.enqueue(.sample("first-plot"))
        #expect(coord.consumeRequest() == .sample("first-plot"))
        #expect(coord.consumeRequest() == nil)
    }
}

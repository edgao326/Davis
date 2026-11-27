import AppKit
import DavisCore
import Foundation

/// Action requested from the Welcome window, File ▸ Open Sample, or Help ▸ Tutorials.
public enum LaunchRequest: Equatable {
    case empty
    case sample(String)
    case importData
    case importDataURLs([URL])
    case tutorial(String)
    case legacyProject(URL)
}

/// Bridges Welcome window / menu actions into SwiftUI's `DocumentGroup` new-document
/// creation so samples, tutorials, and Import Data open as clean untitled projects.
public final class LaunchCoordinator {
    public static let shared = LaunchCoordinator()

    public private(set) var pendingRequest: LaunchRequest?
    public var onShowWelcome: (() -> Void)?
    public var onOpenHandbook: ((String?) -> Void)?

    public init() {}

    public func consumeRequest() -> LaunchRequest? {
        defer { pendingRequest = nil }
        return pendingRequest
    }

    public func enqueue(_ request: LaunchRequest) {
        pendingRequest = request
    }

    public func openNewProject() {
        pendingRequest = .empty
        NSDocumentController.shared.newDocument(nil)
    }

    public func openSample(id: String) {
        pendingRequest = .sample(id)
        NSDocumentController.shared.newDocument(nil)
    }

    public func openImportData() {
        pendingRequest = .importData
        NSDocumentController.shared.newDocument(nil)
    }

    public func openImportData(urls: [URL]) {
        pendingRequest = .importDataURLs(urls)
        NSDocumentController.shared.newDocument(nil)
    }

    public func startTutorial(id: String) {
        pendingRequest = .tutorial(id)
        NSDocumentController.shared.newDocument(nil)
    }

    public func openLegacyProject(_ url: URL) {
        pendingRequest = .legacyProject(url)
        NSDocumentController.shared.newDocument(nil)
    }

    public func openExisting() {
        CommandHelpers.openAnyFile(workspace: nil)
    }

    public func openRecent(_ url: URL) {
        NSDocumentController.shared.openDocument(
            withContentsOf: url, display: true
        ) { _, _, _ in }
    }

    public func showWelcome() {
        onShowWelcome?()
    }

    public func openHandbook(topic: String? = nil) {
        onOpenHandbook?(topic)
    }
}

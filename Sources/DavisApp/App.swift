import AppKit
import DavisUI
import SwiftUI

struct DavisAppMain: App {
    @Environment(\.openWindow) private var openWindow

    init() {
        NSWindow.allowsAutomaticWindowTabbing = false
        AppSettings.shared.applyAppearance()
        StandInEditors.register()
    }

    var body: some Scene {
        DocumentGroup(newDocument: { DavisDocument() }) { file in
            ProjectWindow(document: file.document)
                .onChange(of: file.fileURL) { _, url in
                    if url != nil { file.document.acknowledgeSave() }
                }
                .onAppear {
                    wireAppWindows()
                }
        }
        .defaultLaunchBehavior(.suppressed)
        .windowResizability(.contentMinSize)
        .commands { DavisCommands() }

        Window(String(localized: "Welcome to Davis"), id: "welcome") {
            WelcomeWindowHost()
                .onAppear { wireAppWindows() }
        }
        .defaultLaunchBehavior(.presented)
        .windowResizability(.contentSize)

        Settings {
            SettingsView(settings: AppSettings.shared)
        }

        Window(String(localized: "Davis Handbook"), id: "handbook") {
            HandbookWindow()
        }
        .defaultSize(width: HandbookWindow.width, height: HandbookWindow.height)

        Window(String(localized: "Keyboard Shortcuts"), id: "keyboard-shortcuts") {
            ShortcutsView()
        }
    }

    @MainActor
    private func wireAppWindows() {
        LaunchCoordinator.shared.onShowWelcome = {
            openWindow(id: "welcome")
        }
        LaunchCoordinator.shared.onOpenHandbook = { topic in
            openWindow(id: "handbook")
            if let topic {
                DispatchQueue.main.async {
                    NotificationCenter.default.post(
                        name: .davisOpenHandbookTopic, object: topic)
                }
            }
        }
    }
}

private struct WelcomeWindowHost: View {
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        WelcomeView(onDismiss: { dismissWindow(id: "welcome") })
    }
}

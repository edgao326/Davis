import AppKit
import DavisUI
import SwiftUI

struct DavisAppMain: App {
    @Environment(\.openWindow) private var openWindow

    init() {
        NSWindow.allowsAutomaticWindowTabbing = false
        _ = AppSettings.shared
        StandInEditors.register()
    }

    var body: some Scene {
        DocumentGroup(newDocument: { DavisDocument() }) { file in
            ProjectWindow(document: file.document)
                .onAppear {
                    wireAppWindows()
                }
        }
        .commands { DavisCommands() }

        Window(String(localized: "Welcome to Davis"), id: "welcome") {
            WelcomeWindowHost()
                .onAppear { wireAppWindows() }
        }
        .windowResizability(.contentSize)

        Settings {
            SettingsView(settings: AppSettings.shared)
        }

        Window(String(localized: "Keyboard Shortcuts"), id: "keyboard-shortcuts") {
            ShortcutsView()
        }
    }

    @MainActor
    private func wireAppWindows() {
        LaunchCoordinator.shared.onShowWelcome = {
            openWindow(id: "welcome")
        }
    }
}

private struct WelcomeWindowHost: View {
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        WelcomeView(onDismiss: { dismissWindow(id: "welcome") })
    }
}

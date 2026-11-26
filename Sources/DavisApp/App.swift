import AppKit
import DavisUI
import SwiftUI

struct DavisAppMain: App {
    init() {
        NSWindow.allowsAutomaticWindowTabbing = false
        _ = AppSettings.shared
        StandInEditors.register()
    }

    var body: some Scene {
        DocumentGroup(newDocument: { DavisDocument() }) { file in
            ProjectWindow(document: file.document)
        }
        .commands { DavisCommands() }

        Settings {
            SettingsView(settings: AppSettings.shared)
        }

        Window(String(localized: "Keyboard Shortcuts"), id: "keyboard-shortcuts") {
            ShortcutsView()
        }
    }
}

import AppKit
import DavisUI
import SwiftUI

struct DavisAppMain: App {
    init() {
        NSWindow.allowsAutomaticWindowTabbing = false
        StandInEditors.register()
    }

    var body: some Scene {
        DocumentGroup(newDocument: { DavisDocument() }) { file in
            ProjectWindow(document: file.document)
        }
        .commands { DavisCommands() }

        Window(String(localized: "Keyboard Shortcuts"), id: "keyboard-shortcuts") {
            ShortcutsView()
        }
    }
}

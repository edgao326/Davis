import SwiftUI
import AppKit
import SpikeUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        false
    }
}

struct SpikeAppMain: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Window("Welcome", id: "welcome") {
            VStack(spacing: 12) {
                Text("Welcome to Spike").font(.title)
                Text("Open a document to begin.").foregroundStyle(.secondary)
            }
            .padding(40)
        }

        DocumentGroup(newDocument: { SpikeDocument() }) { file in
            RootView(document: file.document)
        }
        .commands {
            CommandMenu("Analysis") {
                Button("Fit Linear") {}
                    .keyboardShortcut("l", modifiers: [.command, .shift])
            }
        }

        Settings {
            Text("Settings")
        }
    }
}

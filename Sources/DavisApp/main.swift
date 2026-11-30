import AppKit
import DavisIO
import DavisUI
import Foundation
import SwiftUI

let args = CommandLine.arguments

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

/// `--selftest`: in-memory document → snapshot → decode round trip.
func selfTest() -> Never {
    let document = DavisDocument()
    do {
        let files = try document.snapshot(contentType: .davisProject)
        let decoded = try ProjectCodec.decode(files)
        guard decoded.state.tables.count == 1 else {
            fail("selftest: expected 1 table, got \(decoded.state.tables.count)")
        }
        guard SampleCatalog.all.count == 10 else {
            fail("selftest: expected 10 samples, got \(SampleCatalog.all.count)")
        }
        guard TutorialCatalog.all.count == 6 else {
            fail("selftest: expected 6 tutorials, got \(TutorialCatalog.all.count)")
        }
        guard HandbookIndex.shared.orderedPages.count >= 40 else {
            fail("selftest: expected >=40 handbook pages, got \(HandbookIndex.shared.orderedPages.count)")
        }
        print("ok")
        exit(0)
    } catch {
        fail("selftest: \(error)")
    }
}

/// `--selftest-save <dir>`: snapshot + fileWrapper write of a document, read
/// the package back through the same collectFiles path, compare, print "ok".
func selfTestSave(dir: String) -> Never {
    let outDir = URL(fileURLWithPath: dir, isDirectory: true)
    let url = outDir.appendingPathComponent("selftest-save.davis")
    do {
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        let document = DavisDocument()
        let snapshot = try document.snapshot(contentType: .davisProject)
        let wrapper = document.packageWrapper(from: snapshot)
        try wrapper.write(to: url, options: .atomic, originalContentsURL: nil)

        let read = try FileWrapper(url: url)
        var files: [String: Data] = [:]
        DavisDocument.collectFiles(read, into: &files)
        let decoded = try ProjectCodec.decode(files)
        guard decoded.state == document.project.state else {
            fail("selftest-save: state mismatch after round trip")
        }
        guard decoded.workspace == document.workspace.workspaceState() else {
            fail("selftest-save: workspace mismatch after round trip")
        }
        print("ok")
        exit(0)
    } catch {
        fail("selftest-save: \(error)")
    }
}

@discardableResult
func capturePNG(of view: NSView, to url: URL) -> Bool {
    guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
        FileHandle.standardError.write(Data("snapshot: no bitmap rep\n".utf8))
        return false
    }
    view.cacheDisplay(in: view.bounds, to: rep)
    guard let data = rep.representation(using: .png, properties: [:]) else { return false }
    do {
        try data.write(to: url)
        print("wrote \(url.path) \(rep.pixelsWide)x\(rep.pixelsHigh)px")
        return true
    } catch {
        FileHandle.standardError.write(Data("snapshot: \(error)\n".utf8))
        return false
    }
}

/// `--snapshot <dir> [--scene <name>]`: window-server captures of the named
/// scenes in light and dark, captured from the window frame so the title bar
/// and toolbar are included.
func snapshot(dir: URL, sceneName: String?) -> Never {
    StandInEditors.register()
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

    let names = sceneName.map { [$0] } ?? SnapshotScenes.names
    for name in names {
        for dark in [false, true] {
            guard let (view, size) = SnapshotScenes.scene(name) else {
                FileHandle.standardError.write(Data("snapshot: unknown scene \(name)\n".utf8))
                break
            }
            let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            app.appearance = appearance
            let suffix = dark ? "-dark" : ""
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: size.width, height: size.height),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered, defer: false)
            window.title = "Davis"
            window.appearance = appearance
            let hosting = NSHostingView(rootView: view)
            hosting.frame = NSRect(x: 0, y: 0, width: size.width, height: size.height)
            window.contentView = hosting
            window.center()
            window.makeKeyAndOrderFront(nil)
            app.activate(ignoringOtherApps: true)
            window.layoutIfNeeded()
            hosting.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.8))
            // SwiftUI may grow the window past the requested scene size;
            // assert it again and let it settle before capture.
            window.setContentSize(size)
            hosting.frame = NSRect(x: 0, y: 0, width: size.width, height: size.height)
            window.layoutIfNeeded()
            window.displayIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.4))
            // Window-server capture includes native materials and hosted inspector
            // layers, which NSView.cacheDisplay cannot composite correctly.
            let output = dir.appendingPathComponent("\(name)\(suffix).png")
            let capture = Process()
            capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            capture.arguments = ["-x", "-o", "-l", "\(window.windowNumber)", output.path]
            do {
                try capture.run()
                capture.waitUntilExit()
                guard capture.terminationStatus == 0 else { fail("snapshot: capture failed for \(name)") }
                print("wrote \(output.path)")
            } catch {
                fail("snapshot: \(error)")
            }
            window.orderOut(nil)
        }
    }
    exit(0)
}

if args.contains("--selftest-save"), let i = args.firstIndex(of: "--selftest-save"), i + 1 < args.count {
    selfTestSave(dir: args[i + 1])
} else if args.contains("--bench-grid") {
    // Draws the visible part of a 1,000,000 x 20 grid; budget 8 ms/frame.
    if let ms = GridBench.run() {
        print(String(format: "grid draw: %.2f ms per frame (budget 8 ms)", ms))
        exit(ms < 8 ? 0 : 1)
    }
    FileHandle.standardError.write(Data("bench-grid: no bitmap\n".utf8))
    exit(1)
} else if args.contains("--snapshot"), let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count {
    let dir = URL(fileURLWithPath: args[i + 1], isDirectory: true)
    var scene: String?
    if let j = args.firstIndex(of: "--scene"), j + 1 < args.count {
        scene = args[j + 1]
    }
    snapshot(dir: dir, sceneName: scene)
} else if args.contains("--selftest") {
    selfTest()
} else {
    DavisAppMain.main()
}

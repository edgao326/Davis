import AppKit
import SwiftUI
import SpikeUI
import SpikeRender
import Foundation

let args = CommandLine.arguments

func selfTest() -> Never {
    guard let url = SpikeResources.bundle.url(forResource: "hello", withExtension: "txt"),
          let text = try? String(contentsOf: url, encoding: .utf8)
    else {
        FileHandle.standardError.write("selftest: hello.txt not found in \(SpikeResources.bundle.bundleURL.path)\n".data(using: .utf8)!)
        exit(1)
    }
    print(text, terminator: "")
    exit(0)
}

@discardableResult
func capturePNG(of view: NSView, to url: URL) -> Bool {
    guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
        FileHandle.standardError.write("capturePNG: no bitmapImageRep for \(view)\n".data(using: .utf8)!)
        return false
    }
    view.cacheDisplay(in: view.bounds, to: rep)
    guard let data = rep.representation(using: .png, properties: [:]) else { return false }
    do {
        try data.write(to: url)
        print("wrote \(url.path) \(rep.pixelsWide)x\(rep.pixelsHigh)px")
        return true
    } catch {
        FileHandle.standardError.write("capturePNG: \(error)\n".data(using: .utf8)!)
        return false
    }
}

func snapshot(dir: URL) -> Never {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)

    func runPass(dark: Bool) {
        let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        app.appearance = appearance
        let suffix = dark ? "-dark" : ""

        // 1+2: full root view in an offscreen window (never ordered front)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1200, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.appearance = appearance
        let hosting = NSHostingView(rootView: RootView(document: SpikeDocument()))
        hosting.frame = NSRect(x: 0, y: 0, width: 1200, height: 760)
        window.contentView = hosting
        window.layoutIfNeeded()
        hosting.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))

        _ = capturePNG(of: hosting, to: dir.appendingPathComponent("content\(suffix).png"))
        if let frameView = hosting.superview {
            _ = capturePNG(of: frameView, to: dir.appendingPathComponent("frame\(suffix).png"))
        } else {
            FileHandle.standardError.write("snapshot: contentView has no superview\n".data(using: .utf8)!)
        }
        window.orderOut(nil)

        // 3: standalone grid view
        let grid = GridView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        grid.appearance = appearance
        _ = capturePNG(of: grid, to: dir.appendingPathComponent("grid\(suffix).png"))

        // 4: inspector form in a small offscreen window
        let iWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 280, height: 500),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        iWindow.appearance = appearance
        let iHosting = NSHostingView(rootView: SpikeInspector())
        iHosting.frame = NSRect(x: 0, y: 0, width: 280, height: 500)
        iWindow.contentView = iHosting
        iWindow.layoutIfNeeded()
        iHosting.layoutSubtreeIfNeeded()
        iWindow.displayIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        _ = capturePNG(of: iHosting, to: dir.appendingPathComponent("inspector\(suffix).png"))
        iWindow.orderOut(nil)
    }

    runPass(dark: false)
    runPass(dark: true)
    exit(0)
}

func pyBridge() -> Never {
    let script = """
    import sys, json
    req = json.loads(sys.stdin.readline())
    print(json.dumps({"id": req["id"], "result": sum(req["params"]["x"])}))
    """
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/python3")
    proc.arguments = ["-u", "-c", script]
    let inPipe = Pipe()
    let outPipe = Pipe()
    proc.standardInput = inPipe
    proc.standardOutput = outPipe
    proc.standardError = FileHandle.standardError
    do {
        try proc.run()
    } catch {
        FileHandle.standardError.write("pybridge: failed to launch python3: \(error)\n".data(using: .utf8)!)
        exit(1)
    }
    let request = "{\"id\":1,\"method\":\"ping\",\"params\":{\"x\":[1,2,3]}}\n"
    inPipe.fileHandleForWriting.write(request.data(using: .utf8)!)
    let reply = outPipe.fileHandleForReading.readDataToEndOfFile()
    proc.waitUntilExit()
    print(String(data: reply, encoding: .utf8) ?? "")
    exit(proc.terminationStatus)
}

if args.contains("--selftest") {
    selfTest()
} else if let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count {
    let dir = URL(fileURLWithPath: args[i + 1])
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    snapshot(dir: dir)
} else if args.contains("--pybridge") {
    pyBridge()
} else {
    SpikeAppMain.main()
}

import AppKit
import CoreGraphics
import DavisCore
import SwiftUI

extension SnapshotScenes {
    static func part4Scene(_ name: String) -> (AnyView, CGSize)? {
        let welcomeSize = CGSize(width: DS.Size.welcomeWidth, height: DS.Size.welcomeHeight)
        switch name {
        case "settings-general", "settings-tables", "settings-figures", "settings-fitting":
            let defaults = UserDefaults(suiteName: "davis.snapshot.settings") ?? .standard
            defaults.removePersistentDomain(forName: "davis.snapshot.settings")
            let settings = AppSettings(defaults: defaults, syncCore: false)
            let pane = SettingsPane(rawValue: String(name.dropFirst("settings-".count))) ?? .tables
            return (AnyView(SettingsView(settings: settings, initialPane: pane)), settingsSize)
        case "welcome-samples":
            return (AnyView(welcomeSnapshotView(tab: .samples)), welcomeSize)
        case "welcome-samples-wrapping":
            return (AnyView(welcomeSnapshotView(tab: .samples, longTitles: true)), welcomeSize)
        case "welcome-learn":
            return (AnyView(welcomeSnapshotView(tab: .learn)), welcomeSize)
        case "guide-bar":
            return (AnyView(guideBarSnapshotView(showDetails: false)), defaultSize)
        case "guide-bar-details":
            return (AnyView(guideBarSnapshotView(showDetails: true)), defaultSize)
        case "handbook-page":
            return (
                AnyView(HandbookWindow(initialPageID: "analysis-fit-builtin")),
                CGSize(width: HandbookWindow.width, height: HandbookWindow.height)
            )
        case "handbook-learn":
            return (
                AnyView(HandbookWindow(initialPageID: "learn-lab")),
                CGSize(width: HandbookWindow.width, height: HandbookWindow.height)
            )
        case "handbook-search":
            return (
                AnyView(HandbookWindow(initialPageID: "analysis-fit-builtin", initialSearch: "gauss")),
                CGSize(width: HandbookWindow.width, height: HandbookWindow.height)
            )
        case "console":
            return (AnyView(consoleSnapshotView(noPython: false)), CGSize(width: 760, height: 280))
        case "console-no-python":
            return (AnyView(consoleSnapshotView(noPython: true)), CGSize(width: 760, height: 240))
        case "script-editor":
            return (AnyView(scriptEditorSnapshotView()), CGSize(width: 760, height: 420))
        case "import-image":
            return (AnyView(importImageSnapshotView()), CGSize(width: 440, height: 244))
        case "find-replace":
            return (AnyView(findReplaceSnapshotView()), CGSize(width: 760, height: 420))
        default:
            return nil
        }
    }

    private static func guideBarSnapshotView(showDetails: Bool) -> some View {
        let doc = s03Document()
        let tutorial = TutorialCatalog.tutorial(id: "first-plot")
            ?? Tutorial(
                id: "first-plot", title: "Your first plot",
                summary: "Enter a few values and plot them", minutes: 5,
                startSample: nil, steps: [])
        let suite = UserDefaults(suiteName: "davis.snapshot.tutorial") ?? .standard
        let runner = TutorialRunner(tutorial: tutorial, progress: TutorialProgress(defaults: suite))
        runner.stepIndex = 1
        runner.showDetails = showDetails
        return ProjectWindow(document: doc, tutorialRunner: runner)
    }

    private static func welcomeSnapshotView(tab: WelcomeTab, longTitles: Bool = false) -> some View {
        let suite = UserDefaults(suiteName: "davis.snapshot.welcome") ?? .standard
        suite.removePersistentDomain(forName: "davis.snapshot.welcome")
        let progress = TutorialProgress(defaults: suite)
        progress.markCompleted("first-plot")
        let settings = AppSettings(defaults: suite, syncCore: false)
        settings.showWelcomeAtLaunch = true
        let recents = [
            RecentProjectItem(title: "Decay experiment", displayPath: "~/Documents/Decay.davis"),
            RecentProjectItem(title: "Lab meeting plots", displayPath: "~/Documents/LabPlots.davis"),
            RecentProjectItem(title: "Sensor calibration", displayPath: "~/Projects/Sensors/Cal.davis"),
            RecentProjectItem(title: "Beam test June", displayPath: "~/Data/BeamTestJune.davis"),
        ]
        // Exercise the real card with longer names without changing the shipped samples.
        let titles = ["Fit Measurements with Error Bars", "Independent Left and Right Axes"]
        let samples = SampleCatalog.all.enumerated().map { index, entry in
            SampleEntry(
                id: entry.id, title: longTitles && index < titles.count ? titles[index] : entry.title,
                tag: entry.tag, summary: entry.summary,
                packageURL: entry.packageURL, thumbnailURL: entry.thumbnailURL)
        }
        return WelcomeView(
            initialTab: tab,
            settings: settings,
            progress: progress,
            recents: recents,
            samples: samples)
    }

    private static func consoleSnapshotView(noPython: Bool) -> some View {
        let bridge = PythonBridge(settingsPath: { noPython ? "/nonexistent/python3" : "" })
        return ConsoleView(bridge: bridge, forceNoPython: noPython)
    }

    private static func scriptEditorSnapshotView() -> some View {
        let bridge = PythonBridge()
        let sample = """
        import davis

        t = davis.table("Table1")
        x = t["x"]
        t["y2"] = [v * 2 for v in x]
        print("Updated", len(x), "rows")
        """
        return ScriptEditor(
            title: "Transform.py",
            code: .constant(sample),
            bridge: bridge)
    }

    private static func importImageSnapshotView() -> some View {
        let width = 64
        let height = 48
        var rgba = [UInt8](repeating: 255, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let offset = (y * width + x) * 4
                let dx = Double(x - width / 2) / 14.0
                let dy = Double(y - height / 2) / 14.0
                let glow = exp(-(dx * dx + dy * dy))
                rgba[offset] = UInt8(min(255, Int(glow * 240 + 15)))
                rgba[offset + 1] = UInt8(min(255, Int(glow * 180 + Double(x) * 1.1)))
                rgba[offset + 2] = UInt8(min(255, Int(40 + Double(y) * 4.0)))
                rgba[offset + 3] = 255
            }
        }
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo =
            CGImageAlphaInfo.premultipliedLast.rawValue
            | CGBitmapInfo.byteOrder32Big.rawValue
        var data = Data()
        if let ctx = CGContext(
            data: &rgba, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: colorSpace, bitmapInfo: bitmapInfo),
            let cg = ctx.makeImage(),
            let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])
        {
            data = png
        }
        if let model = try? ImageImportModel(data: data, name: "Interference") {
            return AnyView(ImageImportSheet(model: model, onCancel: {}, onImport: {}))
        }
        return AnyView(EmptyView())
    }

    private static func findReplaceSnapshotView() -> some View {
        let doc = s03Document()
        let tableID = doc.project.state.tables.keys.first ?? UUID()
        return VStack(spacing: 0) {
            FindReplaceBar(
                query: .constant("1."),
                replacement: .constant("2."),
                matchCase: .constant(false),
                showReplace: .constant(true),
                matchCount: 4,
                currentIndex: 1,
                onPrevious: {},
                onNext: {},
                onReplace: {},
                onReplaceAll: {},
                onClose: {})
            TableEditorView(
                tableID: tableID,
                workspace: doc.workspace,
                project: doc.project)
        }
    }
}

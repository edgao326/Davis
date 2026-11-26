import DavisCore
import SwiftUI

extension SnapshotScenes {
    static func part4Scene(_ name: String) -> (AnyView, CGSize)? {
        let welcomeSize = CGSize(width: DS.Size.welcomeWidth, height: DS.Size.welcomeHeight)
        switch name {
        case "welcome-samples":
            return (AnyView(welcomeSnapshotView(tab: .samples)), welcomeSize)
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

    private static func welcomeSnapshotView(tab: WelcomeTab) -> some View {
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
        return WelcomeView(
            initialTab: tab,
            settings: settings,
            progress: progress,
            recents: recents)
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
}

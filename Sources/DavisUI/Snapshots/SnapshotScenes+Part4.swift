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
        default:
            return nil
        }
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
}

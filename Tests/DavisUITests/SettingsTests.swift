import DavisCore
import DavisUI
import Foundation
import Testing

@Suite("SettingsTests")
struct SettingsTests {
    private enum FixtureError: Error { case failed }

    @Test func settingsRoundTripThroughUserDefaults() {
        let suite = "davis.test.settings.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            Issue.record("Failed to create UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suite) }

        let writer = AppSettings(defaults: defaults, syncCore: false)
        writer.showWelcomeAtLaunch = false
        writer.undoLevels = 250
        writer.defaultProjectLocation = "/tmp/DavisProjects"
        writer.newTableRows = 45
        writer.newTableColumns = 5
        writer.defaultNumberFormatKind = "decimal"
        writer.defaultNumberDigits = 4
        writer.decimalSeparator = .comma
        writer.missingValueWords = "NA, missing, -"
        writer.appearance = .dark

        let reader = AppSettings(defaults: defaults, syncCore: false)
        #expect(reader.showWelcomeAtLaunch == false)
        #expect(reader.undoLevels == 250)
        #expect(reader.defaultProjectLocation == "/tmp/DavisProjects")
        #expect(reader.newTableRows == 45)
        #expect(reader.newTableColumns == 5)
        #expect(reader.defaultNumberFormatKind == "decimal")
        #expect(reader.defaultNumberDigits == 4)
        #expect(reader.decimalSeparator == .comma)
        #expect(reader.missingValueWords == "NA, missing, -")
        #expect(reader.appearance == .dark)
        writer.appearance = .system
        #expect(reader.resolvedColumnFormat == .decimal(places: 4))
        #expect(reader.parsedMissingTokens == ["NA", "missing", "-"])
    }

    @Test func newTableAndSessionUseConfiguredDefaults() throws {
        let suite = "davis.test.tabledefaults.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            Issue.record("Failed to create UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suite) }

        let outside = CoreDefaults.current
        try CoreDefaults.withDefaults {
            let settings = AppSettings(defaults: defaults, syncCore: true)
            settings.newTableRows = 12
            settings.newTableColumns = 4
            settings.defaultNumberFormatKind = "scientific"
            settings.defaultNumberDigits = 3
            settings.undoLevels = 42

            var state = ProjectState()
            let id = try state.addTable(name: "Table1")
            let table = try #require(state.tables[id])
            #expect(table.rowCount == 12)
            #expect(table.columns.count == 4)
            #expect(table.columns.first?.format == .scientific(places: 2))

            let session = ProjectSession(state: state)
            #expect(session.undoLimit == 42)
        }
        #expect(CoreDefaults.current == outside)
    }

    @Test func isolatedSettingsDoNotPublishCoreDefaults() throws {
        let suite = "davis.test.isolatedsettings.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let original = CoreDefaults(defaultTableRows: 15, defaultNumberFormat: .decimal(places: 2))
        CoreDefaults.withDefaults(original) {
            let settings = AppSettings(defaults: defaults, syncCore: false)
            #expect(CoreDefaults.current == original)
            settings.newTableRows = 18
            settings.defaultNumberFormatKind = "scientific"
            #expect(CoreDefaults.current == original)
            #expect(AppSettings(defaults: defaults, syncCore: false).newTableRows == 18)
        }
    }

    @Test func scopedDefaultsRestoreTheOuterValueOnError() {
        let outer = CoreDefaults(defaultTableRows: 15)
        let inner = CoreDefaults(defaultTableRows: 18)
        CoreDefaults.withDefaults(outer) {
            #expect(throws: FixtureError.failed) {
                try CoreDefaults.withDefaults(inner) {
                    #expect(CoreDefaults.current == inner)
                    throw FixtureError.failed
                }
            }
            #expect(CoreDefaults.current == outer)
        }
    }
}

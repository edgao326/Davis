import AppKit
import DavisCore
import Foundation

/// Persisted application preferences (UI §17, part-2 M7).
/// Stored in `UserDefaults` and mirrored into `CoreDefaults.current`.
@Observable
public final class AppSettings {
    public static let shared = AppSettings()

    private enum Keys {
        static let showWelcomeAtLaunch = "davis.settings.showWelcomeAtLaunch"
        static let undoLevels = "davis.settings.undoLevels"
        static let defaultProjectLocation = "davis.settings.defaultProjectLocation"
        static let newTableRows = "davis.settings.newTableRows"
        static let newTableColumns = "davis.settings.newTableColumns"
        static let defaultNumberFormatKind = "davis.settings.defaultNumberFormatKind"
        static let defaultNumberDigits = "davis.settings.defaultNumberDigits"
        static let decimalSeparator = "davis.settings.decimalSeparator"
        static let missingValueWords = "davis.settings.missingValueWords"
        static let appearance = "davis.settings.appearance"
    }

    private let defaults: UserDefaults
    private var loading = false
    private let appliesAppearance: Bool

    /// System, Light or Dark for the app's windows; figures stay paper-white.
    public var appearance: AppAppearance = .system {
        didSet {
            save()
            applyAppearance()
        }
    }

    public var showWelcomeAtLaunch: Bool = true {
        didSet { save() }
    }
    public var undoLevels: Int = 100 {
        didSet { save() }
    }
    public var defaultProjectLocation: String = "" {
        didSet { save() }
    }
    public var newTableRows: Int = 30 {
        didSet { save() }
    }
    public var newTableColumns: Int = 2 {
        didSet { save() }
    }
    public var defaultNumberFormatKind: String = "automatic" {
        didSet { save() }
    }
    public var defaultNumberDigits: Int = 6 {
        didSet { save() }
    }
    public var decimalSeparator: DecimalSeparatorPreference = .system {
        didSet { save() }
    }
    public var missingValueWords: String = "NA, N/A, nan, null, --, -" {
        didSet { save() }
    }
    public var defaultFigureTheme: String = "Plain" {
        didSet { save() }
    }
    public var defaultFigureSizePreset: String = "Default" {
        didSet { save() }
    }
    public var defaultExportDPI: Int = 300 {
        didSet { save() }
    }
    public var defaultFitAlgorithm: String = "scaledLM" {
        didSet { save() }
    }
    public var defaultFitTolerance: Double = 1e-4 {
        didSet { save() }
    }
    public var defaultFitMaxIterations: Int = 1000 {
        didSet { save() }
    }
    public var defaultFitCurvePoints: Int = 100 {
        didSet { save() }
    }

    public init(defaults: UserDefaults = .standard, syncCore: Bool = true) {
        self.defaults = defaults
        appliesAppearance = syncCore
        loading = true
        if let raw = defaults.string(forKey: Keys.appearance),
            let value = AppAppearance(rawValue: raw)
        {
            appearance = value
        }
        if defaults.object(forKey: Keys.showWelcomeAtLaunch) != nil {
            showWelcomeAtLaunch = defaults.bool(forKey: Keys.showWelcomeAtLaunch)
        }
        if defaults.object(forKey: Keys.undoLevels) != nil {
            undoLevels = max(1, defaults.integer(forKey: Keys.undoLevels))
        }
        if let loc = defaults.string(forKey: Keys.defaultProjectLocation) {
            defaultProjectLocation = loc
        }
        if defaults.object(forKey: Keys.newTableRows) != nil {
            newTableRows = max(1, defaults.integer(forKey: Keys.newTableRows))
        }
        if defaults.object(forKey: Keys.newTableColumns) != nil {
            newTableColumns = max(1, defaults.integer(forKey: Keys.newTableColumns))
        }
        if let kind = defaults.string(forKey: Keys.defaultNumberFormatKind) {
            defaultNumberFormatKind = kind
        }
        if defaults.object(forKey: Keys.defaultNumberDigits) != nil {
            defaultNumberDigits = min(15, max(1, defaults.integer(forKey: Keys.defaultNumberDigits)))
        }
        if let raw = defaults.string(forKey: Keys.decimalSeparator),
            let pref = DecimalSeparatorPreference(rawValue: raw)
        {
            decimalSeparator = pref
        }
        if let words = defaults.string(forKey: Keys.missingValueWords) {
            missingValueWords = words
        }
        loading = false
        if syncCore { syncToCore() }
    }

    public var resolvedColumnFormat: ColumnFormat {
        let style = TableNumberStyle(rawValue: defaultNumberFormatKind) ?? .automatic
        return style.format(digits: defaultNumberDigits)
    }

    public var parsedMissingTokens: [String] {
        missingValueWords
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// Sets the app-wide appearance; only the settings that sync to the core
    /// (the shared instance) drive the app.
    public func applyAppearance() {
        guard appliesAppearance, !loading else { return }
        NSApplication.shared.appearance = appearance.nsAppearance
    }

    public func syncToCore() {
        CoreDefaults.current = CoreDefaults(
            defaultTableRows: newTableRows,
            defaultTableColumns: newTableColumns,
            defaultNumberFormat: resolvedColumnFormat,
            decimalSeparator: decimalSeparator,
            missingTokens: parsedMissingTokens,
            undoLevels: undoLevels)
    }

    private func save() {
        guard !loading else { return }
        defaults.set(showWelcomeAtLaunch, forKey: Keys.showWelcomeAtLaunch)
        defaults.set(undoLevels, forKey: Keys.undoLevels)
        defaults.set(defaultProjectLocation, forKey: Keys.defaultProjectLocation)
        defaults.set(newTableRows, forKey: Keys.newTableRows)
        defaults.set(newTableColumns, forKey: Keys.newTableColumns)
        defaults.set(defaultNumberFormatKind, forKey: Keys.defaultNumberFormatKind)
        defaults.set(defaultNumberDigits, forKey: Keys.defaultNumberDigits)
        defaults.set(decimalSeparator.rawValue, forKey: Keys.decimalSeparator)
        defaults.set(missingValueWords, forKey: Keys.missingValueWords)
        defaults.set(appearance.rawValue, forKey: Keys.appearance)
        syncToCore()
    }
}

public enum AppAppearance: String, CaseIterable {
    case system, light, dark

    public var title: String {
        switch self {
        case .system: return String(localized: "System")
        case .light: return String(localized: "Light")
        case .dark: return String(localized: "Dark")
        }
    }

    public var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

import Foundation
import Synchronization

/// Decimal separator preference for typing and pasting numbers (UI §17).
public enum DecimalSeparatorPreference: String, CaseIterable, Codable, Equatable {
    case system
    case period
    case comma
}

/// Core-level defaults synchronized from `AppSettings` (UI §17, part-2 M7).
/// Pure Foundation so `DavisCore` never imports SwiftUI or AppKit.
public struct CoreDefaults: Equatable {
    public var defaultTableRows: Int
    public var defaultTableColumns: Int
    public var defaultNumberFormat: ColumnFormat
    public var decimalSeparator: DecimalSeparatorPreference
    public var missingTokens: [String]
    public var undoLevels: Int

    public init(
        defaultTableRows: Int = 30,
        defaultTableColumns: Int = 2,
        defaultNumberFormat: ColumnFormat = .automaticDecimal(places: 6),
        decimalSeparator: DecimalSeparatorPreference = .system,
        missingTokens: [String] = ["NA", "N/A", "nan", "null", "--", "-"],
        undoLevels: Int = 100
    ) {
        self.defaultTableRows = max(1, defaultTableRows)
        self.defaultTableColumns = max(1, defaultTableColumns)
        self.defaultNumberFormat = defaultNumberFormat
        self.decimalSeparator = decimalSeparator
        self.missingTokens = missingTokens
        self.undoLevels = max(1, undoLevels)
    }

    private final class Storage: Sendable {
        let defaults: Mutex<CoreDefaults>

        init(_ defaults: CoreDefaults) {
            self.defaults = Mutex(defaults)
        }
    }

    private static let processDefaults = Storage(CoreDefaults())
    @TaskLocal private static var scopedDefaults: Storage?

    /// The active defaults updated by `AppSettings`.
    public static var current: CoreDefaults {
        get { (scopedDefaults ?? processDefaults).defaults.withLock { $0 } }
        set { (scopedDefaults ?? processDefaults).defaults.withLock { $0 = newValue } }
    }

    /// Gives the operation its own defaults without changing other tasks' defaults.
    public static func withDefaults<Result>(
        _ defaults: CoreDefaults = CoreDefaults(), operation: () throws -> Result
    ) rethrows -> Result {
        try $scopedDefaults.withValue(Storage(defaults), operation: operation)
    }
}

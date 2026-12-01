import DavisCore
import DavisIO
import Foundation

/// One file queued for the Import Data sheet.
public struct ImportFile: Identifiable, Equatable {
    public let id: UUID
    public var name: String
    public var data: Data

    public init(id: UUID = UUID(), name: String, data: Data) {
        self.id = id
        self.name = name
        self.data = data
    }
}

/// Destination mode for imported data (UI §13).
public enum ImportMode: String, CaseIterable, Codable, Equatable {
    case newTable
    case newColumns
    case newRows
    case replaceTable

    public var label: String {
        switch self {
        case .newTable: return String(localized: "New table")
        case .newColumns: return String(localized: "New columns")
        case .newRows: return String(localized: "New rows")
        case .replaceTable: return String(localized: "Replace current table")
        }
    }
}

/// UI separator picker choices (UI §13).
public enum SeparatorChoice: String, CaseIterable, Codable, Equatable {
    case automatic, tab, comma, semicolon, space, custom

    public var label: String {
        switch self {
        case .automatic: return String(localized: "Automatic")
        case .tab: return String(localized: "Tab")
        case .comma: return String(localized: "Comma")
        case .semicolon: return String(localized: "Semicolon")
        case .space: return String(localized: "Space")
        case .custom: return String(localized: "Custom")
        }
    }
}

/// UI decimal separator choices (UI §13).
public enum DecimalChoice: String, CaseIterable, Codable, Equatable {
    case period, comma, system

    public var label: String {
        switch self {
        case .period: return String(localized: "Period")
        case .comma: return String(localized: "Comma")
        case .system: return String(localized: "System")
        }
    }

    public func resolved(locale: Locale = .current) -> DecimalSeparator {
        switch self {
        case .period: return .period
        case .comma: return .comma
        case .system: return locale.decimalSeparator == "," ? .comma : .period
        }
    }
}

/// One column in the live import preview.
public struct ImportPreviewColumn {
    public var index: Int
    public var column: Column
    public var kind: ImportedColumnKind
    public var unreadableRows: Set<Int>
    public var totalUnreadable: Int
    public var missingRows: Set<Int>
    public var totalMissing: Int
}

/// Live preview state for the active file (first 100 rows).
public struct ImportPreview {
    public var columns: [ImportPreviewColumn]
    public var rawRows: [[String]]
    public var totalRowCount: Int
    public var totalUnreadable: Int
    public var hasHeader: Bool

    public var totalMissing: Int { columns.reduce(0) { $0 + $1.totalMissing } }
}

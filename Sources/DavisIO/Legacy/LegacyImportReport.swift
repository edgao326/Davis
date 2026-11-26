import Foundation

/// Summary of what a `.sciprj` / `.sciprj.gz` import brought in and what was skipped
/// (docs/plan/part-4-learn-python-release.md M6).
public struct LegacyImportReport: Equatable, Sendable {
    public var scidavisVersion: String
    public var tablesImported: Int
    public var matricesImported: Int
    public var figuresImported: Int
    public var notesImported: Int
    public var notImported: [String]
    public var warnings: [String]

    public init(
        scidavisVersion: String = "",
        tablesImported: Int = 0,
        matricesImported: Int = 0,
        figuresImported: Int = 0,
        notesImported: Int = 0,
        notImported: [String] = [],
        warnings: [String] = []
    ) {
        self.scidavisVersion = scidavisVersion
        self.tablesImported = tablesImported
        self.matricesImported = matricesImported
        self.figuresImported = figuresImported
        self.notesImported = notesImported
        self.notImported = notImported
        self.warnings = warnings
    }

    public var summarySentence: String {
        var parts: [String] = []
        if tablesImported > 0 { parts.append("\(tablesImported) \(tablesImported == 1 ? "table" : "tables")") }
        if matricesImported > 0 { parts.append("\(matricesImported) \(matricesImported == 1 ? "matrix" : "matrices")") }
        if figuresImported > 0 { parts.append("\(figuresImported) \(figuresImported == 1 ? "figure" : "figures")") }
        if notesImported > 0 { parts.append("\(notesImported) \(notesImported == 1 ? "note" : "notes")") }
        let importedText = parts.isEmpty ? "No items imported." : "Imported " + parts.joined(separator: ", ") + "."
        if notImported.isEmpty { return importedText }
        return "\(importedText) Not imported: \(notImported.joined(separator: ", "))."
    }
}

public enum SciprjError: Error, LocalizedError, Equatable {
    case invalidHeader
    case truncatedFile(String)
    case decompressionFailed(String)
    case xmlParseFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidHeader:
            return "This file does not start with a SciDAVis project header."
        case .truncatedFile(let detail):
            return "The SciDAVis project file appears truncated: \(detail)."
        case .decompressionFailed(let detail):
            return "Could not decompress the .sciprj.gz file: \(detail)."
        case .xmlParseFailed(let detail):
            return "Could not read a table or matrix in the project file: \(detail)."
        }
    }
}

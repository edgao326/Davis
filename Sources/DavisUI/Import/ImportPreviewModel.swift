import DavisCore
import DavisIO
import Foundation

/// Persisted import preferences when "Remember these options" is checked.
private struct SavedImportOptions: Codable {
    var mode: ImportMode
    var separatorChoice: SeparatorChoice
    var customSeparator: String
    var skipLines: Int
    var firstRowIsHeader: Bool
    var decimalChoice: DecimalChoice
    var mergeRepeatedSeparators: Bool
    var trimWhitespace: Bool
    var missingWordsText: String
    var encoding: TextEncoding
}

/// Plain, testable model driving `ImportSheet` (UI §13, Part 2 M5).
@Observable
public final class ImportPreviewModel: Identifiable {
    public let id = UUID()
    public static let maxPreviewRows = 100
    public static let defaultsKey = "DavisImportOptions"

    public let files: [ImportFile]
    public let hasTargetTable: Bool
    public let targetTableID: UUID?
    public let isClipboard: Bool
    public var activeFileIndex: Int = 0 {
        didSet {
            guard activeFileIndex != oldValue else { return }
            resetOverrides()
            refreshPreview()
        }
    }

    public var mode: ImportMode = .newTable
    public var separatorChoice: SeparatorChoice = .automatic { didSet { refreshPreview() } }
    public var customSeparator: String = "|" { didSet { refreshPreview() } }
    public var skipLines: Int = 0 { didSet { refreshPreview() } }
    public var firstRowIsHeader: Bool = true { didSet { refreshPreview() } }
    public var decimalChoice: DecimalChoice = .period { didSet { refreshPreview() } }
    public var mergeRepeatedSeparators: Bool = false { didSet { refreshPreview() } }
    public var trimWhitespace: Bool = true { didSet { refreshPreview() } }
    public var missingWordsText: String = "NA, NaN, -" { didSet { refreshPreview() } }
    public var encoding: TextEncoding = .automatic { didSet { refreshPreview() } }
    public var rememberOptions: Bool = false

    public var typeOverrides: [Int: ImportedColumnKind] = [:] { didSet { refreshPreview() } }
    public var roleOverrides: [Int: ColumnRole] = [:] { didSet { refreshPreview() } }
    public var unitOverrides: [Int: String] = [:] { didSet { refreshPreview() } }

    public private(set) var detectedOptions = TextImportOptions()
    public private(set) var preview: ImportPreview?
    public private(set) var errorMessage: String?
    var applyError: String?

    private let defaults: UserDefaults

    public init(
        files: [ImportFile],
        hasTargetTable: Bool = false,
        defaults: UserDefaults = .standard,
        useSavedDefaults: Bool = true,
        targetTableID: UUID? = nil,
        isClipboard: Bool = false
    ) {
        self.files = files
        self.hasTargetTable = hasTargetTable || targetTableID != nil
        self.targetTableID = targetTableID
        self.isClipboard = isClipboard
        self.defaults = defaults
        if let first = files.first {
            detectedOptions = TextImporter.detect(first.data)
            skipLines = detectedOptions.skipLines
            firstRowIsHeader = detectedOptions.firstRowIsHeader
            decimalChoice = detectedOptions.decimal == .comma ? .comma : .period
            mergeRepeatedSeparators = detectedOptions.mergeRepeatedSeparators
        }
        if useSavedDefaults, let saved = Self.loadSaved(from: defaults) {
            mode = self.hasTargetTable ? saved.mode : .newTable
            separatorChoice = saved.separatorChoice
            customSeparator = saved.customSeparator
            skipLines = saved.skipLines
            firstRowIsHeader = saved.firstRowIsHeader
            decimalChoice = saved.decimalChoice
            mergeRepeatedSeparators = saved.mergeRepeatedSeparators
            trimWhitespace = saved.trimWhitespace
            missingWordsText = saved.missingWordsText
            encoding = saved.encoding
            rememberOptions = true
        }
        refreshPreview()
    }

    public convenience init(clipboardText: String, targetTableID: UUID? = nil) {
        self.init(
            files: [ImportFile(name: String(localized: "Pasted Data"), data: Data(clipboardText.utf8))],
            useSavedDefaults: false, targetTableID: targetTableID, isClipboard: true)
    }

    public var activeFile: ImportFile? {
        files[safe: activeFileIndex]
    }

    public func effectiveOptions(for data: Data) -> TextImportOptions {
        var options = TextImportOptions()
        let detected = TextImporter.detect(data)
        switch separatorChoice {
        case .automatic: options.separator = detected.separator
        case .tab: options.separator = .tab
        case .comma: options.separator = .comma
        case .semicolon: options.separator = .semicolon
        case .space: options.separator = .space
        case .custom:
            options.separator = customSeparator.isEmpty ? .automatic : .custom(customSeparator)
        }
        options.skipLines = max(0, skipLines)
        options.firstRowIsHeader = firstRowIsHeader
        options.decimal = decimalChoice.resolved()
        options.mergeRepeatedSeparators = mergeRepeatedSeparators
        options.trimWhitespace = trimWhitespace
        options.missingTokens = missingWordsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        options.encoding = encoding
        return options
    }

    public func setColumnKind(_ kind: ImportedColumnKind, at column: Int) {
        typeOverrides[column] = kind
    }

    public func setColumnRole(_ role: ColumnRole, at column: Int) {
        roleOverrides[column] = role
    }

    public func resetOverrides() {
        typeOverrides = [:]
        roleOverrides = [:]
        unitOverrides = [:]
    }

    public func refreshPreview() {
        applyError = nil
        guard let file = activeFile else {
            preview = nil
            errorMessage = String(localized: "No file selected.")
            return
        }
        let options = effectiveOptions(for: file.data)
        do {
            let fullRaw = try TextImporter.readRaw(file.data, options: options)
            let previewRows = Array(fullRaw.rows.prefix(Self.maxPreviewRows))
            let columns = parsedColumns(fullRaw, options: options, applyOverrides: true).enumerated().map { c, parsed in
                ImportPreviewColumn(
                    index: c, column: sliceColumn(parsed.column, limit: Self.maxPreviewRows),
                    kind: parsed.kind,
                    unreadableRows: parsed.unreadableRows.filter { $0 < Self.maxPreviewRows },
                    totalUnreadable: parsed.unreadableRows.count,
                    missingRows: parsed.missingRows.filter { $0 < Self.maxPreviewRows },
                    totalMissing: parsed.missingRows.count)
            }
            preview = ImportPreview(
                columns: columns, rawRows: previewRows,
                totalRowCount: fullRaw.totalRowCount,
                totalUnreadable: columns.reduce(0) { $0 + $1.totalUnreadable },
                hasHeader: fullRaw.hasHeader)
            errorMessage = nil
        } catch {
            preview = nil
            errorMessage = error.localizedDescription
        }
    }

    public var footerSummary: String {
        guard let preview else { return errorMessage ?? "" }
        let cols = preview.columns.count
        let rows = preview.totalRowCount
        let colWord = cols == 1 ? String(localized: "column") : String(localized: "columns")
        let rowWord = rows == 1 ? String(localized: "row") : String(localized: "rows")
        let rowsFormatted = rows.formatted(.number.grouping(.automatic))
        var summary = "\(cols) \(colWord) · \(rowsFormatted) \(rowWord)"
        if preview.totalMissing > 0 {
            summary += " · " + String(localized: "\(preview.totalMissing) missing")
        }
        if preview.totalUnreadable > 0 {
            let n = preview.totalUnreadable
            let cellWord = n == 1 ? String(localized: "cell") : String(localized: "cells")
            summary +=
                " · \(n) \(cellWord) "
                + String(localized: "could not be read as the chosen type")
        }
        return summary
    }

    /// Optional note shown when European format (semicolon + decimal comma) is detected.
    public var detectionNote: String? {
        if detectedOptions.separator == .semicolon && detectedOptions.decimal == .comma
            && decimalChoice == .comma
            && (separatorChoice == .automatic || separatorChoice == .semicolon)
        {
            return String(localized: "Semicolon separator and decimal comma detected.")
        }
        return nil
    }

    public func importTable(from file: ImportFile, applyOverrides: Bool = true) throws
        -> ImportedTable
    {
        let options = effectiveOptions(for: file.data)
        let raw = try TextImporter.readRaw(file.data, options: options)
        let imported = parsedColumns(raw, options: options, applyOverrides: applyOverrides).map {
            ImportedColumn(column: $0.column, unreadable: $0.unreadableRows.count)
        }
        return ImportedTable(
            name: file.name, columns: imported, rowCount: raw.totalRowCount,
            hasHeader: raw.hasHeader)
    }

    private func parsedColumns(
        _ raw: RawImportedTable, options: TextImportOptions, applyOverrides: Bool
    ) -> [ParsedImportedColumn] {
        let names = raw.columnNames
        return (0..<raw.columnCount).map { c in
            let fields = raw.rows.map { c < $0.count ? $0[c] : "" }
            var parsed = TextImporter.parseColumn(
                index: c, fields: fields,
                name: names[c],
                options: options, columnCount: raw.columnCount,
                typeOverride: applyOverrides ? typeOverrides[c] : nil,
                roleOverride: applyOverrides ? roleOverrides[c] : nil)
            if applyOverrides, let unit = unitOverrides[c] {
                parsed.column.unit = unit.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            return parsed
        }
    }

    /// Applies the import to `state` using `mode`, returning affected table IDs.
    @discardableResult
    public func apply(to state: inout ProjectState, targetTable: UUID?) throws -> [UUID] {
        saveRememberedIfNeeded()
        var affected: [UUID] = []
        let effectiveMode: ImportMode = targetTable == nil ? .newTable : mode
        if effectiveMode != .newTable, let targetTable, state.tables[targetTable] == nil {
            throw EditError(String(localized: "The destination table no longer exists."))
        }
        for (index, file) in files.enumerated() {
            let imported = try importTable(from: file, applyOverrides: index == activeFileIndex)
            let cols = imported.columns.map { $0.column }
            switch effectiveMode {
            case .newTable:
                let id = try state.addTable(
                    name: file.name.isEmpty ? "Table1" : file.name,
                    rows: imported.rowCount, columns: cols.count)
                if var table = state.tables[id] {
                    table.columns = cols
                    table.rowCount = imported.rowCount
                    state.tables[id] = table
                }
                affected.append(id)
            case .newColumns:
                guard let id = targetTable, var table = state.tables[id] else { continue }
                let newRows = max(table.rowCount, imported.rowCount)
                if newRows > table.rowCount {
                    table.columns = table.columns.map { padColumn($0, to: newRows) }
                    table.rowCount = newRows
                }
                for col in cols {
                    var column = padColumn(col, to: newRows)
                    column.name = state.uniqueColumnName(in: table, base: col.name)
                    table.columns.append(column)
                }
                state.tables[id] = table
                if !affected.contains(id) { affected.append(id) }
            case .newRows:
                guard let id = targetTable, var table = state.tables[id] else { continue }
                let oldRows = table.rowCount
                let newRows = oldRows + imported.rowCount
                while table.columns.count < cols.count {
                    let next = cols[table.columns.count]
                    var blank = next
                    blank.id = UUID()
                    blank.values = ProjectState.emptyValues(like: next.values, count: oldRows)
                    blank.name = state.uniqueColumnName(in: table, base: next.name)
                    table.columns.append(blank)
                }
                for c in table.columns.indices {
                    if c < cols.count {
                        table.columns[c] = appendColumn(table.columns[c], with: cols[c])
                    } else {
                        table.columns[c] = padColumn(table.columns[c], to: newRows)
                    }
                }
                table.rowCount = newRows
                state.tables[id] = table
                if !affected.contains(id) { affected.append(id) }
            case .replaceTable:
                guard let id = targetTable, var table = state.tables[id] else { continue }
                table.columns = cols
                table.rowCount = imported.rowCount
                state.tables[id] = table
                if !affected.contains(id) { affected.append(id) }
            }
        }
        return affected
    }

    public func saveRememberedIfNeeded() {
        guard !isClipboard else { return }
        if rememberOptions {
            let saved = SavedImportOptions(
                mode: mode, separatorChoice: separatorChoice,
                customSeparator: customSeparator, skipLines: skipLines,
                firstRowIsHeader: firstRowIsHeader, decimalChoice: decimalChoice,
                mergeRepeatedSeparators: mergeRepeatedSeparators,
                trimWhitespace: trimWhitespace, missingWordsText: missingWordsText,
                encoding: encoding)
            if let data = try? JSONEncoder().encode(saved) {
                defaults.set(data, forKey: Self.defaultsKey)
            }
        } else {
            defaults.removeObject(forKey: Self.defaultsKey)
        }
    }

    private static func loadSaved(from defaults: UserDefaults) -> SavedImportOptions? {
        guard let data = defaults.data(forKey: defaultsKey) else { return nil }
        return try? JSONDecoder().decode(SavedImportOptions.self, from: data)
    }

    private func sliceColumn(_ column: Column, limit: Int) -> Column {
        var copy = column
        switch column.values {
        case .number(let a): copy.values = .number(Array(a.prefix(limit)))
        case .date(let a): copy.values = .date(Array(a.prefix(limit)))
        case .text(let a): copy.values = .text(Array(a.prefix(limit)))
        }
        return copy
    }

    private func padColumn(_ column: Column, to count: Int) -> Column {
        var copy = column
        switch column.values {
        case .number(var a):
            if a.count < count { a.append(contentsOf: repeatElement(.nan, count: count - a.count)) }
            copy.values = .number(a)
        case .date(var a):
            if a.count < count { a.append(contentsOf: repeatElement(.nan, count: count - a.count)) }
            copy.values = .date(a)
        case .text(var a):
            if a.count < count { a.append(contentsOf: repeatElement("", count: count - a.count)) }
            copy.values = .text(a)
        }
        return copy
    }

    private func appendColumn(_ existing: Column, with incoming: Column) -> Column {
        var copy = existing
        switch (existing.values, incoming.values) {
        case (.number(var a), .number(let b)):
            a.append(contentsOf: b)
            copy.values = .number(a)
        case (.date(var a), .date(let b)):
            a.append(contentsOf: b)
            copy.values = .date(a)
        case (.text(var a), .text(let b)):
            a.append(contentsOf: b)
            copy.values = .text(a)
        case (.text(var a), .number(let b)):
            a.append(contentsOf: b.map { $0.isNaN ? "" : String($0) })
            copy.values = .text(a)
        case (.text(var a), .date(let b)):
            a.append(contentsOf: b.map { $0.isNaN ? "" : String($0) })
            copy.values = .text(a)
        case (.number(var a), .text(let b)):
            a.append(contentsOf: b.map { Double($0) ?? .nan })
            copy.values = .number(a)
        case (.number(var a), .date(let b)):
            a.append(contentsOf: b)
            copy.values = .number(a)
        case (.date(var a), .number(let b)):
            a.append(contentsOf: b)
            copy.values = .date(a)
        case (.date(var a), .text(let b)):
            a.append(contentsOf: repeatElement(.nan, count: b.count))
            copy.values = .date(a)
        }
        return copy
    }
}

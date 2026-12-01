import DavisCore
import Foundation

struct AnalysisInputReference {
    let table: UUID
    let columns: [UUID]
    var rows: Range<Int>?
    var selection: RowSet?

    init?(spec: DerivationSpec) {
        if case .fit(let s) = spec {
            self.init(table: s.input.table, columns: [s.input.x, s.input.y, s.uncertaintyColumn].compactMap { $0 },
                rows: s.input.rows)
            return
        }
        if let input = spec.analysisDataRange {
            let uncertainty = spec.isSignalMethod ? nil : input.yError
            self.init(table: input.table, columns: [input.x, input.y, uncertainty].compactMap { $0 }, rows: input.rows)
            return
        }
        switch spec {
        case .statistics(let s): self.init(table: s.table, columns: s.columns, rows: s.rows)
        case .frequencyCount(let s): self.init(table: s.table, columns: [s.column])
        case .study(let s):
            self.init(
                table: s.input.table, columns: StudyRole.allCases.compactMap { s.input.roles[$0] },
                rows: s.input.scope.rows, selection: s.input.scope.selection)
        case .fft(let s):
            self.init(table: s.table, columns: [s.x, s.real, s.imaginary].compactMap { $0 },
                rows: s.scope?.rows, selection: s.scope?.selection)
        case .correlate(let s): self.init(table: s.table, columns: [s.x, s.y].compactMap { $0 })
        case .convolve(let s): self.init(table: s.table, columns: [s.signal, s.response])
        default: return nil
        }
    }

    private init(table: UUID, columns: [UUID], rows: Range<Int>? = nil, selection: RowSet? = nil) {
        self.table = table
        self.columns = columns
        self.rows = rows
        self.selection = selection
    }
}

extension DerivationSpec {
    var isStudy: Bool {
        if case .study = self { return true }
        return false
    }

    var showsTableOutputOnly: Bool {
        switch self {
        case .statistics, .frequencyCount, .fft, .correlate, .convolve: true
        default: false
        }
    }

    var analysisDataRange: DataRange? {
        switch self {
        case .fit(let s): s.input
        case .fftFilter(let s): s.input
        case .smooth(let s): s.input
        case .interpolate(let s): s.input
        case .integrate(let s): s.input
        case .differentiate(let s): s.input
        default: nil
        }
    }
}

extension CommandDefinitions {
    private enum SelectedRows {
        case all, range(Range<Int>), disjoint
    }

    private static func selectedRows(_ context: CommandContext) -> SelectedRows {
        guard let id = activeTable(context), let table = context.state.tables[id],
            let selection = context.workspace.tableSelection
        else { return .all }
        switch selection {
        case .cells(let anchor, let active) where anchor.row == active.row:
            return .all
        case .cells, .rows:
            let rows = selection.rowSet(limit: table.rowCount)
            if rows.count == table.rowCount { return .all }
            let ranges = rows.rangeView
            if ranges.count == 1, let range = ranges.first { return .range(range) }
            return rows.isEmpty ? .all : .disjoint
        case .columns, .all:
            return .all
        }
    }

    static func setupRangeAvailability(_ context: CommandContext) -> CommandAvailability {
        guard resolveDataRange(context) != nil else { return needsSeriesOrY }
        if case .disjoint = selectedRows(context) {
            return .disabled(String(localized: "Select a continuous row range for this analysis."))
        }
        return .enabled
    }

    static func resolveSetupDataRange(_ context: CommandContext) -> DataRange? {
        guard var range = resolveDataRange(context) else { return nil }
        switch selectedRows(context) {
        case .all: break
        case .range(let rows): range.rows = rows
        case .disjoint: return nil
        }
        return range
    }

    static func draftUsingCurrentSelection(_ draft: AnalysisDraft, context: CommandContext) -> AnalysisDraft? {
        guard let spec = specUsingCurrentSelection(draft.spec, context: context) else { return nil }
        let source = figureAnalysisSource(context)
        let replacement = AnalysisDraft(
            name: draft.name, spec: spec, live: draft.live, origin: source?.origin,
            xAxis: source?.series.xAxis ?? .bottom, yAxis: source?.series.yAxis ?? .left)
        replacement.addCurveToFigure = draft.addCurveToFigure
        return replacement
    }

    static func specUsingCurrentSelection(_ spec: DerivationSpec, context: CommandContext) -> DerivationSpec? {
        if spec.analysisDataRange != nil {
            guard let range = resolveSetupDataRange(context) else { return nil }
            switch spec {
            case .fit(var s):
                if case .column = s.weighting, s.input.table != range.table { return nil }
                if s.weighting == .yError, range.yError == nil { return nil }
                s.input = range
                return .fit(s)
            case .fftFilter(var s): s.input = range; return .fftFilter(s)
            case .smooth(var s): s.input = range; return .smooth(s)
            case .interpolate(var s): s.input = range; return .interpolate(s)
            case .integrate(var s): s.input = range; return .integrate(s)
            case .differentiate(var s): s.input = range; return .differentiate(s)
            default: return nil
            }
        }
        if case .fft(var s) = spec, let range = resolveSetupDataRange(context) {
            if s.table != range.table { s.imaginary = nil }
            s.table = range.table
            s.x = range.x
            s.real = range.y
            s.scope = range.signalScope
            return .fft(s)
        }
        if case .study(let s) = spec, let method = StatisticsStudyMethod(rawValue: s.method.rawValue) {
            var settings = s.settings
            settings[StatisticsStudyMethod.firstGroup] = nil
            settings[StatisticsStudyMethod.secondGroup] = nil
            return studySpec(method, context: context, settings: settings).map(DerivationSpec.study)
        }
        guard let table = activeTable(context) else { return nil }
        let columns = selectedNumericColumns(context)
        switch spec {
        case .statistics(var s):
            let pair = s.kind == .pearson || s.kind == .spearman
            guard pair ? columns.count == 2 : !columns.isEmpty else { return nil }
            s.table = table
            s.columns = columns
            switch selectedRows(context) {
            case .all: s.rows = nil
            case .range(let rows): s.rows = rows
            case .disjoint: return nil
            }
            return .statistics(s)
        case .frequencyCount(var s) where columns.count == 1:
            s.table = table; s.column = columns[0]; return .frequencyCount(s)
        case .correlate(var s) where columns.count == (s.y == nil ? 1 : 2):
            s.table = table; s.x = columns[0]; s.y = columns.dropFirst().first; return .correlate(s)
        case .convolve(var s) where columns.count == 2:
            s.table = table; s.signal = columns[0]; s.response = columns[1]; return .convolve(s)
        default: return nil
        }
    }
}

extension DataRange {
    var signalScope: RowScope? {
        let scope = RowScope(rows: rows, xMin: xMin, xMax: xMax)
        return scope == .all ? nil : scope
    }
}

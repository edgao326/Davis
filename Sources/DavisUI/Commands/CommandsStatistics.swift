import DavisCore
import Foundation

extension CommandDefinitions {
    static func statisticsCommands(into r: CommandRegistry) {
        for (id, title, kind) in [
            ("table.statisticsColumns", String(localized: "Column Statistics"), StatisticsKind.columns),
            ("table.statisticsRows", String(localized: "Row Statistics"), StatisticsKind.rows),
            ("statistics.quartiles", String(localized: "Quartiles"), StatisticsKind.quartiles),
        ] {
            register(id, title: title, section: 0, requiredCount: nil) { table, columns in
                .statistics(StatisticsSpec(table: table, columns: columns, kind: kind))
            }
        }
        register("analysis.frequencyCount", title: String(localized: "Frequency Count"), section: 0, requiredCount: 1) {
            .frequencyCount(FrequencyCountSpec(table: $0, column: $1[0]))
        }
        for (id, title, kind) in [
            ("statistics.pearson", String(localized: "Pearson Correlation"), StatisticsKind.pearson),
            ("statistics.spearman", String(localized: "Spearman Correlation"), StatisticsKind.spearman),
        ] {
            register(id, title: title, section: 1, requiredCount: 2) { table, columns in
                .statistics(StatisticsSpec(table: table, columns: columns, kind: kind))
            }
        }

        func register(
            _ id: String, title: String, section: Int, requiredCount: Int?,
            spec: @escaping (UUID, [UUID]) -> DerivationSpec
        ) {
            r.register(
                AppCommand(
                    id: id, title: title, menuPath: ["Statistics"], section: section,
                    isEnabled: { ctx in
                        guard let id = activeTable(ctx), let table = ctx.state.tables[id] else { return needsTable }
                        guard !statisticsColumns(ctx, table: table, requiredCount: requiredCount).isEmpty else {
                            switch requiredCount {
                            case 1: return .disabled(String(localized: "Select one numeric column."))
                            case 2: return .disabled(String(localized: "Select two numeric columns."))
                            default: return .disabled(String(localized: "Select at least one numeric column."))
                            }
                        }
                        return .enabled
                    },
                    run: { ctx in
                        guard let id = activeTable(ctx), let table = ctx.state.tables[id] else { return }
                        let columns = statisticsColumns(ctx, table: table, requiredCount: requiredCount)
                        guard !columns.isEmpty else { return }
                        runTableAnalysis(ctx, title: title, spec: spec(id, columns))
                    }))
        }
    }

    private static func statisticsColumns(_ ctx: CommandContext, table: Table, requiredCount: Int?) -> [UUID] {
        let selected = selectedColumns(ctx)
        let indexes = selected.isEmpty && requiredCount == nil ? Array(table.columns.indices) : selected
        let numeric: [UUID] = indexes.compactMap { index in
            let column = table.columns[index]
            if case .number = column.values { return column.id }
            return nil
        }
        if let requiredCount, numeric.count != requiredCount || indexes.count != requiredCount { return [] }
        return numeric
    }
}

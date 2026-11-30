import DavisCore
import Foundation

/// SciDAVis table analyses that act on the selected columns and write a live
/// output table: Frequency Count, Correlate, Autocorrelate, Convolve and
/// Deconvolve. Each opens its output beside the source and its settings in
/// the Analysis tab.
extension CommandDefinitions {
    static func signalCommands(into r: CommandRegistry) {
        let one = CommandAvailability.disabled(String(localized: "Select one numeric column."))
        let two = CommandAvailability.disabled(String(localized: "Select two numeric columns."))
        func register(
            _ id: String, _ title: String, count: Int, _ disabled: CommandAvailability,
            _ spec: @escaping (UUID, [UUID]) -> DerivationSpec
        ) {
            r.register(
                AppCommand(
                    id: id, title: title, menuPath: ["Analysis"], section: 3,
                    isEnabled: { ctx in
                        guard activeTable(ctx) != nil else { return needsTable }
                        return selectedNumericColumns(ctx).count == count ? .enabled : disabled
                    },
                    run: { ctx in
                        guard let table = activeTable(ctx) else { return }
                        let columns = selectedNumericColumns(ctx)
                        guard columns.count == count else { return }
                        runTableAnalysis(ctx, title: title, spec: spec(table, columns))
                    }))
        }
        register("analysis.frequencyCount", String(localized: "Frequency Count"), count: 1, one) {
            .frequencyCount(FrequencyCountSpec(table: $0, column: $1[0]))
        }
        register("analysis.correlate", String(localized: "Correlate"), count: 2, two) {
            .correlate(CorrelateSpec(table: $0, x: $1[0], y: $1[1]))
        }
        register("analysis.autocorrelate", String(localized: "Autocorrelate"), count: 1, one) {
            .correlate(CorrelateSpec(table: $0, x: $1[0]))
        }
        register("analysis.convolve", String(localized: "Convolve"), count: 2, two) {
            .convolve(ConvolveSpec(table: $0, signal: $1[0], response: $1[1]))
        }
        register("analysis.deconvolve", String(localized: "Deconvolve"), count: 2, two) {
            .convolve(ConvolveSpec(table: $0, signal: $1[0], response: $1[1], operation: .deconvolve))
        }
    }

    /// Selected numeric columns of the active table, left to right.
    static func selectedNumericColumns(_ ctx: CommandContext) -> [UUID] {
        guard let id = activeTable(ctx), let table = ctx.state.tables[id] else { return [] }
        return selectedColumns(ctx).compactMap { index in
            let column = table.columns[index]
            if case .number = column.values { return column.id }
            return nil
        }
    }

    /// Adds a live derivation, opens its output table (beside the source
    /// when the window is wide enough) and shows it in the Analysis tab.
    static func runTableAnalysis(_ ctx: CommandContext, title: String, spec: DerivationSpec) {
        var derivationID: UUID?
        _ = ctx.project.perform(title) { state in
            derivationID = try state.addDerivation(name: title, spec: spec)
        }
        guard let derivationID, let derivation = ctx.state.derivations[derivationID] else { return }
        let output = derivation.output.table
        if (ctx.window?.frame.width ?? 0) >= 1100 {
            ctx.workspace.openInSplit(.table(output), state: ctx.state)
        } else {
            ctx.workspace.open(.table(output), state: ctx.state)
        }
        ctx.workspace.analysisDraft = AnalysisDraft.from(derivation: derivation)
        ctx.workspace.inspectorVisible = true
        ctx.workspace.inspectorTab = "Analysis"
    }
}

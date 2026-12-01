import AppKit
import DavisCore
import DavisIO
import SwiftUI

/// Registers every command of this part (UI §16: File, Edit, View, Table,
/// Matrix, Window, Help minus the later-part items). Menus, toolbar, context
/// menus and the palette all read this registry (architecture §12).
public enum CommandDefinitions {
    static var featureFunctionBarTasks: [FunctionBarTask] {
        preparationFunctionBarTasks + statisticsStudyTasks + notebookFunctionBarTasks
    }
    static var featureAnalysisForms: [AnalysisFormRegistration] {
        [StudyMethodForm.registration, SignalMethodForm.registration]
    }

    /// Registers every command into `registry`.
    public static func registerAll(into registry: CommandRegistry) {
        fileCommands(into: registry)
        editCommands(into: registry)
        preparationCommands(into: registry)
        viewCommands(into: registry)
        tableCommands(into: registry)
        matrixCommands(into: registry)
        matrixRowCommands(into: registry)
        plotAndFigureCommands(into: registry)
        figureToolCommands(into: registry)
        analysisCommands(into: registry)
        statisticsCommands(into: registry)
        statisticsStudyCommands(into: registry)
        signalCommands(into: registry)
        windowHelpCommands(into: registry)
        notebookCommands(into: registry)
    }

    // MARK: - Shared availability

    static let needsSelection = CommandAvailability.disabled(
        String(localized: "Select an item in the sidebar first."))
    static let needsFigure = CommandAvailability.disabled(
        String(localized: "Open a figure to use this."))
    static let needsTable = CommandAvailability.disabled(
        String(localized: "Open a table to use this."))
    static let needsMatrix = CommandAvailability.disabled(
        String(localized: "Open a matrix to use this."))
    static let needsSplit = CommandAvailability.disabled(
        String(localized: "No split is open."))
    static let noTab = CommandAvailability.disabled(
        String(localized: "No tab is open."))
    static let noWindow = CommandAvailability.disabled(
        String(localized: "No window is focused."))

    static func needsColumns(_ action: String) -> CommandAvailability {
        .disabled(String(localized: "Select one or more columns to \(action)."))
    }

    static func needsCells(_ action: String) -> CommandAvailability {
        .disabled(String(localized: "Select cells to \(action)."))
    }

    // MARK: - Shared lookups

    static func activeTable(_ ctx: CommandContext) -> UUID? {
        guard case .table(let id)? = ctx.activeItem else { return nil }
        return id
    }

    static func activeMatrix(_ ctx: CommandContext) -> UUID? {
        guard case .matrix(let id)? = ctx.activeItem else { return nil }
        return id
    }

    /// A table the command should act on even when the sidebar selection sits
    /// elsewhere: the focused pane's active tab.
    static func targetTable(_ ctx: CommandContext) -> UUID? {
        if case .table(let id)? = ctx.workspace.selection { return id }
        return activeTable(ctx)
    }
}

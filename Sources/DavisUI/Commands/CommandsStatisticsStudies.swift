import DavisCore
import Foundation

extension CommandDefinitions {
    private static var statisticsStudies: [(StatisticsStudyMethod, FunctionBarGroup)] {
        [(.groupedSummary, .explore), (.oneSampleT, .analyze), (.welchT, .analyze),
         (.oneWayANOVA, .analyze), (.chiSquare, .analyze)]
    }

    static var statisticsStudyTasks: [FunctionBarTask] {
        statisticsStudies.map { method, group in
            FunctionBarTask(group, studyCommandID(method), method.descriptor.question.title + "…")
        }
    }

    static func statisticsStudyCommands(into registry: CommandRegistry) {
        for (method, _) in statisticsStudies {
            let title = method.descriptor.question.title + "…"
            registry.register(AppCommand(
                id: studyCommandID(method), title: title, menuPath: ["Statistics"], section: 2,
                isEnabled: { activeTable($0) == nil ? needsTable : .enabled },
                run: { context in
                    guard let spec = studySpec(method, context: context) else { return }
                    context.workspace.requestAnalysisChange {
                        $0.presentAnalysis(AnalysisDraft(name: method.descriptor.question.title, spec: .study(spec)))
                    }
                }))
        }
    }

    static func studySpec(
        _ method: StatisticsStudyMethod, context: CommandContext, settings: [String: StudySetting] = [:]
    ) -> StudySpec? {
        guard let id = activeTable(context), let table = context.state.tables[id] else { return nil }
        let descriptor = method.descriptor
        var roles: [StudyRole: UUID] = [:]
        let selected = context.workspace.tableSelection
        if descriptor.roles.first?.role == .response, let selected {
            let numbers = selected.columnSet(limit: table.columns.count).filter { index in
                if case .text = table.columns[index].values { return false }
                return true
            }
            if numbers.count == 1, let index = numbers.first {
                roles[.response] = table.columns[index].id
            }
        }
        let scope: RowScope
        switch selected {
        case .cells(let anchor, let active) where anchor.row == active.row:
            scope = .all
        case .rows, .cells:
            let rows = selected?.rowSet(limit: table.rowCount)
            scope = rows.map { $0.count == table.rowCount ? .all : .rows(RowSet(ranges: Array($0.rangeView))) } ?? .all
        default: scope = .all
        }
        return StudySpec(question: descriptor.question, method: method.id,
                         input: .init(table: id, roles: roles, scope: scope), settings: settings)
    }

    private static func studyCommandID(_ method: StatisticsStudyMethod) -> String {
        "study." + method.descriptor.question.rawValue
    }
}

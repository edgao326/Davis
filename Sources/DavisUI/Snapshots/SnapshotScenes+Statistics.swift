import DavisCore
import SwiftUI

extension SnapshotScenes {
    static let statisticsStudySceneNames = ["study-paired-setup", "study-sparse-warning", "study-valid-result"]

    static func statisticsStudyScene(_ name: String) -> (AnyView, CGSize)? {
        let method: StatisticsStudyMethod
        let columns: [(String, String, ColumnValues)]
        let committed: Bool
        switch name {
        case "study-paired-setup":
            method = .pairedT
            columns = [("After", "cm", .number([11, 14, 17, 16, 22])),
                       ("Before", "cm", .number([10, 11, 15, 15, 17]))]
            committed = false
        case "study-sparse-warning":
            method = .chiSquare
            columns = [("Treatment", "", .text(["Control", "Treatment", "Treatment", "Treatment"])),
                       ("Outcome", "", .text(["No", "Yes", "Yes", "Yes"]))]
            committed = true
        case "study-valid-result":
            method = .oneSampleT
            columns = [("Length", "cm", .number([9, 10, 12, 13, 15, .nan]))]
            committed = true
        default:
            return nil
        }
        var state = ProjectState()
        guard let first = columns.first, let table = try? state.addTable(
            name: "Measurements", rows: first.2.count, columns: columns.count)
        else { return nil }
        for (index, column) in columns.enumerated() {
            state.tables[table]?.columns[index].name = column.0
            state.tables[table]?.columns[index].unit = column.1
            state.tables[table]?.columns[index].values = column.2
        }
        guard let ids = state.tables[table]?.columns.map(\.id) else { return nil }
        let descriptor = method.descriptor
        var roles = Dictionary(uniqueKeysWithValues: zip(descriptor.roles.map(\.role), ids))
        if !committed { roles[.second] = nil }
        let settings: [String: StudySetting] = method == .oneSampleT ? [StatisticsStudyMethod.nullMean: .number(10)] : [:]
        let spec = StudySpec(question: descriptor.question, method: method.id,
                             input: .init(table: table, roles: roles), settings: settings)
        let document = DavisDocument(state: state, workspace: WorkspaceState())
        document.workspace.open(.table(table), state: state)
        let draft = AnalysisDraft(name: descriptor.question.title, spec: .study(spec))
        if committed { _ = draft.commit(into: document.project, workspace: document.workspace) }
        document.workspace.presentAnalysis(draft)
        return (AnyView(ProjectWindow(document: document)), minSize)
    }
}

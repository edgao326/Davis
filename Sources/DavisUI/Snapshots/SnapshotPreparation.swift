import DavisCore
import SwiftUI

extension SnapshotScenes {
    static func preparationScene(_ name: String) -> (AnyView, CGSize)? {
        guard ["paste-preview", "prepare-data", "prepared-table"].contains(name) else { return nil }
        let model = ImportPreviewModel(clipboardText: "Time\tTemperature\n0\t20\n1\tNA\n2\t22\n3\tNA\n4\t21")
        model.unitOverrides = [0: "s", 1: "°C"]
        if name == "paste-preview" {
            return (AnyView(ImportSheet(model: model, onCancel: {}, onImport: {})), importSize)
        }
        var state = ProjectState()
        guard let tableID = (try? model.apply(to: &state, targetTable: nil))?.first,
            let table = state.tables[tableID],
            let selection = TablePreparationSelection(table: table, selection: .all)
        else { return nil }
        if name == "prepare-data" {
            return (
                AnyView(PreparationSheet(selection: selection, project: ProjectModel(state: state))),
                CGSize(width: DS.Size.settingsWidth, height: DS.Size.importSheetHeight))
        }
        do {
            let preview = try selection.preview(in: state, rule: .missing)
            try state.applyPreparation(preview)
        } catch { return nil }
        var workspace = WorkspaceState()
        workspace.panes = [.init(tabs: [.table(tableID)], activeTab: .table(tableID))]
        workspace.inspectorVisible = false
        workspace.panelVisible = false
        let document = DavisDocument(state: state, workspace: workspace)
        document.workspace.selection = .table(tableID)
        return (AnyView(ProjectWindow(document: document)), minSize)
    }
}

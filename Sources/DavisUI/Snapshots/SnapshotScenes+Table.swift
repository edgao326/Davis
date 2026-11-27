import DavisCore
import Foundation

extension SnapshotScenes {
    static func emptyTableDocument() -> DavisDocument {
        let document = DavisDocument(request: .empty)
        if let id = document.project.state.tables.keys.first {
            document.workspace.open(.table(id), state: document.project.state)
        }
        return document
    }

    static func editedTwoPanesDocument() -> DavisDocument {
        let document = twoPanesDocument()
        if case .table(let id)? = document.workspace.activeItem {
            _ = document.project.perform("Edit cell") {
                try $0.setCell(table: id, column: 0, row: 0, text: "1.5")
            }
        }
        return document
    }

    static func addTableSnapshotMetadata(to state: inout ProjectState, table: UUID) {
        let xID = state.tables[table]?.columns.first?.id
        try? state.setTableShowsComments(table: table, show: true)
        try? state.editColumn(table: table, column: 0, keyPath: \.unit, value: "s")
        try? state.editColumn(table: table, column: 0, keyPath: \.longName, value: "Time")
        try? state.setColumnComment(table: table, column: 0, comment: "Sensor A")
        try? state.setColumnErrorTarget(table: table, column: 2, target: xID)
    }
}

import DavisCore
import Foundation

extension SnapshotScenes {
    static func addTableSnapshotMetadata(to state: inout ProjectState, table: UUID) {
        let xID = state.tables[table]?.columns.first?.id
        try? state.setTableShowsComments(table: table, show: true)
        try? state.editColumn(table: table, column: 0, keyPath: \.unit, value: "s")
        try? state.editColumn(table: table, column: 0, keyPath: \.longName, value: "Time")
        try? state.setColumnComment(table: table, column: 0, comment: "Sensor A")
        try? state.setColumnErrorTarget(table: table, column: 2, target: xID)
    }
}

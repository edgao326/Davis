import DavisCore
import SwiftUI

enum SidebarGroup: CaseIterable, Identifiable {
    case tables, plots, fits, notes

    var id: Self { self }

    var title: String {
        switch self {
        case .tables: return String(localized: "Tables")
        case .plots: return String(localized: "Plots")
        case .fits: return String(localized: "Fits")
        case .notes: return String(localized: "Notes")
        }
    }

    var symbol: String {
        switch self {
        case .tables: return "tablecells"
        case .plots: return "chart.xyaxis.line"
        case .fits: return "waveform.path"
        case .notes: return "note.text"
        }
    }
}

extension SidebarTree {
    static func groupedRows(
        state: ProjectState, expanded: Set<UUID>, filter: String
    ) -> [(group: SidebarGroup, rows: [Row])] {
        let fitTables = Set(state.derivations.values.compactMap { derivation -> UUID? in
            if case .fit = derivation.spec { return derivation.output.tableID }
            return nil
        })

        return SidebarGroup.allCases.compactMap { group in
            var grouped = state
            grouped.folders = [:]

            func include(_ node: NodeRef) -> Bool {
                switch node {
                case .folder(let id):
                    guard var folder = state.folders[id] else { return false }
                    let isEmpty = folder.children.isEmpty
                    folder.children = folder.children.filter(include)
                    guard id == state.rootFolder || !folder.children.isEmpty
                        || (isEmpty && group == .tables)
                    else { return false }
                    grouped.folders[id] = folder
                    return true
                case .table(let id): return group == (fitTables.contains(id) ? .fits : .tables)
                case .matrix: return group == .tables
                case .figure: return group == .plots
                case .note: return group == .notes
                case .notebook: return false
                }
            }

            _ = include(.folder(state.rootFolder))
            let rows = Self.rows(state: grouped, expanded: expanded, filter: filter)
            return filter.isEmpty || !rows.isEmpty ? (group, rows) : nil
        }
    }
}

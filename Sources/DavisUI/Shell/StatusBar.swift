import AppKit
import DavisCore
import SwiftUI

/// The 22 pt status bar: left = open item + size, centre = hint, right =
/// selection stats (UI §14.2).
public struct StatusBar: View {
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel
    @State private var visibleMetrics = Set(SelectionMetric.allCases)

    private var metrics: [SelectionMetric] {
        SelectionMetric.allCases.filter { visibleMetrics.contains($0) }
    }

    public var body: some View {
        let _ = project.revision
        HStack {
            Text(leftText)
                .font(DS.Fonts.status)
                .foregroundStyle(DS.secondaryLabel)
                .lineLimit(1)
            Spacer()
            Text(workspace.hint)
                .font(DS.Fonts.status)
                .foregroundStyle(DS.tertiaryLabel)
                .lineLimit(1)
            Spacer()
            if case .figure = workspace.activeItem, !workspace.cursorCoords.isEmpty {
                statusText(workspace.cursorCoords)
            } else if let stats = currentStatistics {
                Button {
                    copyStats(stats)
                } label: {
                    statusText(stats.summary(showing: metrics))
                }
                .buttonStyle(.plain)
                .help(String(localized: "Click to copy statistics; Control-click to choose metrics"))
                .contextMenu {
                    Button(String(localized: "Copy Statistics")) { copyStats(stats) }
                    Divider()
                    ForEach(SelectionMetric.allCases, id: \.self) { metric in
                        Toggle(metric.title, isOn: Binding(
                            get: { visibleMetrics.contains(metric) },
                            set: { show in
                                if show { visibleMetrics.insert(metric) }
                                else { visibleMetrics.remove(metric) }
                            }))
                        .disabled(metrics.count == 1 && metrics.contains(metric))
                    }
                }
            }
        }
        .padding(.horizontal, DS.Space.l)
        .frame(height: DS.Size.statusBar)
        .frame(maxWidth: .infinity)
        .background(DS.controlBackground)
        .overlay(alignment: .top) {
            Rectangle().fill(DS.separator).frame(height: 1)
        }
    }

    private var leftText: String {
        guard let node = workspace.activeItem,
            let name = project.state.itemName(node)
        else { return "" }
        return "\(name) · \(sizeDescription(node))"
    }

    var currentStatistics: SelectionStatistics? {
        switch workspace.activeItem {
        case .table(let id):
            guard let selection = workspace.tableStatisticsSelections[id],
                let table = project.state.tables[id]
            else { return nil }
            return TableGridAdapter.statistics(of: selection, in: table)
        case .matrix:
            return workspace.selectionStats
        default:
            return nil
        }
    }

    private func statusText(_ text: String) -> some View {
        Text(text)
            .font(DS.Fonts.status)
            .foregroundStyle(DS.secondaryLabel)
            .lineLimit(1)
    }

    private func copyStats(_ stats: SelectionStatistics) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(stats.copyText(showing: metrics), forType: .string)
    }

    private func sizeDescription(_ node: NodeRef) -> String {
        switch node {
        case .table(let id):
            guard let table = project.state.tables[id] else { return "" }
            return "\(table.rowCount) × \(table.columns.count)"
        case .matrix(let id):
            guard let matrix = project.state.matrices[id] else { return "" }
            return "\(matrix.rows) × \(matrix.columns)"
        case .note(let id):
            let count = project.state.notes[id]?.text.count ?? 0
            return count == 1
                ? String(localized: "1 character")
                : String(localized: "\(count) characters")
        case .notebook:
            let count = project.state.notebook?.blocks.count ?? 0
            return count == 1 ? String(localized: "1 block") : String(localized: "\(count) blocks")
        case .figure(let id):
            guard let figure = project.state.figures[id] else { return "" }
            if figure.plot3D != nil { return String(localized: "3D plot") }
            let n = figure.layers.count
            return n == 1
                ? String(localized: "1 layer")
                : String(localized: "\(n) layers")
        case .folder(let id):
            let count = project.state.folders[id]?.children.count ?? 0
            return count == 1
                ? String(localized: "1 item")
                : String(localized: "\(count) items")
        }
    }
}

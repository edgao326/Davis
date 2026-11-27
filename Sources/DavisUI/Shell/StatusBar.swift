import AppKit
import DavisCore
import SwiftUI

/// The 22 pt status bar: left = open item + size, centre = hint, right =
/// selection stats (UI §14.2).
public struct StatusBar: View {
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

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
            Button {
                copyStats()
            } label: {
                Text(rightText)
                    .font(DS.Fonts.status)
                    .foregroundStyle(DS.secondaryLabel)
                    .lineLimit(1)
            }
            .buttonStyle(.plain)
            .help(
                workspace.selectionStats == nil
                    ? ""
                    : String(localized: "Copy the statistics"))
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

    private var rightText: String {
        if case .figure = workspace.activeItem, !workspace.cursorCoords.isEmpty {
            return workspace.cursorCoords
        }
        if let stats = workspace.selectionStats { return stats.summary }
        guard let node = workspace.selection ?? workspace.activeItem,
            case .table(let id) = node,
            let table = project.state.tables[id]
        else { return "" }
        return TableStats.summary(of: table)
    }

    private func copyStats() {
        guard let stats = workspace.selectionStats else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(stats.copyText, forType: .string)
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

/// Column statistics for the status bar's right slot (§14.2).
public enum TableStats {
    /// "n 9   mean 5.189   sd 2.079   min 2   max 8.3   sum 46.7" over the
    /// first Y column with values.
    public static func summary(of table: DavisCore.Table) -> String {
        guard
            let column = table.columns.first(where: { $0.role == .y })
                ?? table.columns.first,
            case .number(let values) = column.values
        else { return "" }
        let clean = values.filter { !$0.isNaN }
        guard !clean.isEmpty else { return "" }
        let n = clean.count
        let sum = clean.reduce(0, +)
        let mean = sum / Double(n)
        let variance =
            n > 1
            ? clean.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(n - 1)
            : 0
        let sd = variance.squareRoot()
        let low = clean.min() ?? 0
        let high = clean.max() ?? 0
        func fmt(_ value: Double) -> String {
            String(format: "%.4g", value)
        }
        return "n \(n)   mean \(fmt(mean))   sd \(fmt(sd))"
            + "   min \(fmt(low))   max \(fmt(high))   sum \(fmt(sum))"
    }
}

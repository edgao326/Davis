import AppKit
import DavisCore
import DavisIO
import SwiftUI

/// The preview table on the right side of `ImportSheet` (first 100 rows).
struct ImportPreviewGrid: View {
    @Bindable var model: ImportPreviewModel
    let preview: ImportPreview

    var body: some View {
        GeometryReader { geo in
            ScrollView([.horizontal, .vertical]) {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                    Section(header: headerRow) {
                        ForEach(preview.rawRows.indices, id: \.self) { row in
                            dataRow(row)
                        }
                    }
                }
                .frame(
                    minWidth: geo.size.width, minHeight: geo.size.height,
                    alignment: .topLeading)
            }
            .background(DS.textBackground)
        }
    }

    private var headerRow: some View {
        HStack(spacing: 0) {
            Rectangle()
                .fill(DS.gridHeaderFill)
                .frame(width: DS.Size.gridRowHeader, height: DS.Size.gridHeader)
                .overlay(alignment: .trailing) {
                    Rectangle().fill(DS.gridLine).frame(width: DS.Size.hairline)
                }
            ForEach(preview.columns, id: \.index) { col in
                headerCell(col)
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(DS.separator).frame(height: DS.Size.hairline)
        }
    }

    private func headerCell(_ col: ImportPreviewColumn) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.xxs) {
            Text(col.column.axisTitle)
                .font(DS.Fonts.dataHeader)
                .foregroundStyle(DS.label)
                .lineLimit(1)
                .help(col.column.axisTitle)
            HStack(spacing: DS.Space.xs) {
                Menu {
                    Button(String(localized: "Numeric")) {
                        model.setColumnKind(.number, at: col.index)
                    }
                    Button(String(localized: "Text")) {
                        model.setColumnKind(.text, at: col.index)
                    }
                    Button(String(localized: "Date & Time")) {
                        model.setColumnKind(.date, at: col.index)
                    }
                } label: {
                    Text(kindLabel(col.kind))
                        .font(DS.Fonts.dataMeta)
                        .foregroundStyle(DS.secondaryLabel)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                Text("·")
                    .font(DS.Fonts.dataMeta)
                    .foregroundStyle(DS.tertiaryLabel)
                Menu {
                    ForEach(Self.allRoles, id: \.self) { role in
                        Button(roleMenuTitle(role)) {
                            model.setColumnRole(role, at: col.index)
                        }
                    }
                } label: {
                    Text(roleShortLabel(col.column.role))
                        .font(DS.Fonts.dataMeta)
                        .foregroundStyle(DS.secondaryLabel)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, DS.Size.gridCellPadding)
        .frame(width: columnWidth(col), height: DS.Size.gridHeader, alignment: .leading)
        .background(DS.gridHeaderFill)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(DS.roleColor(col.column.role))
                .frame(height: DS.Size.roleBar)
        }
        .overlay(alignment: .trailing) {
            Rectangle().fill(DS.gridLine).frame(width: DS.Size.hairline)
        }
    }

    private func dataRow(_ row: Int) -> some View {
        HStack(spacing: 0) {
            Text("\(row + 1)")
                .font(DS.Fonts.dataMeta)
                .foregroundStyle(DS.secondaryLabel)
                .frame(
                    width: DS.Size.gridRowHeader - DS.Size.gridCellPadding,
                    height: DS.Size.gridRow, alignment: .trailing
                )
                .padding(.trailing, DS.Size.gridCellPadding)
                .background(DS.gridHeaderFill)
                .overlay(alignment: .trailing) {
                    Rectangle().fill(DS.gridLine).frame(width: DS.Size.hairline)
                }
            ForEach(preview.columns, id: \.index) { col in
                dataCell(row: row, col: col)
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(DS.gridLine).frame(height: DS.Size.hairline)
        }
    }

    private func dataCell(row: Int, col: ImportPreviewColumn) -> some View {
        let unreadable = col.unreadableRows.contains(row)
        let missing = col.missingRows.contains(row)
        let raw = preview.rawRows[safe: row]?[safe: col.index] ?? ""
        let text = unreadable ? raw : missing ? "—" : formattedValue(col.column, row: row)
        let isNumeric = col.kind != .text
        return Text(text)
            .font(DS.Fonts.data)
            .foregroundStyle(unreadable ? DS.systemRed : missing ? DS.secondaryLabel : DS.label)
            .accessibilityLabel(missing ? String(localized: "Missing value") : text)
            .lineLimit(1)
            .padding(.horizontal, DS.Size.gridCellPadding)
            .frame(
                width: columnWidth(col), height: DS.Size.gridRow,
                alignment: isNumeric ? .trailing : .leading
            )
            .background(unreadable ? DS.unreadableCellFill : Color.clear)
            .overlay(alignment: .trailing) {
                Rectangle().fill(DS.gridLine).frame(width: DS.Size.hairline)
            }
    }

    private func columnWidth(_ column: ImportPreviewColumn) -> CGFloat {
        let standard = DS.Size.gridColumn
        guard !column.column.unit.isEmpty else { return standard }
        let textWidth = (column.column.axisTitle as NSString)
            .size(withAttributes: [.font: DS.NSFonts.dataHeader]).width
        return min(standard * 2, max(standard, ceil(textWidth) + DS.Size.gridCellPadding * 2))
    }

    private func formattedValue(_ column: Column, row: Int) -> String {
        switch column.values {
        case .number(let a):
            guard let v = a[safe: row], !v.isNaN else { return "" }
            return CellFormatter.display(v, format: column.format)
        case .date(let a):
            guard let v = a[safe: row], !v.isNaN else { return "" }
            return CellFormatter.display(v, format: column.format)
        case .text(let a):
            return a[safe: row] ?? ""
        }
    }

    private func kindLabel(_ kind: ImportedColumnKind) -> String {
        switch kind {
        case .number: return String(localized: "Num")
        case .text: return String(localized: "Text")
        case .date: return String(localized: "Date")
        }
    }

    private static let allRoles: [ColumnRole] = [
        .x, .y, .z, .xError, .yError, .label, .none,
    ]

    private func roleShortLabel(_ role: ColumnRole) -> String {
        switch role {
        case .x: return "X"
        case .y: return "Y"
        case .z: return "Z"
        case .xError: return "xErr"
        case .yError: return "yErr"
        case .label: return String(localized: "Label")
        case .none: return String(localized: "None")
        }
    }

    private func roleMenuTitle(_ role: ColumnRole) -> String {
        switch role {
        case .x: return String(localized: "X")
        case .y: return String(localized: "Y")
        case .z: return String(localized: "Z")
        case .xError: return String(localized: "X Error")
        case .yError: return String(localized: "Y Error")
        case .label: return String(localized: "Label")
        case .none: return String(localized: "None")
        }
    }
}

import DavisCore
import SwiftUI

public struct TablePreparationSelection: Equatable, Hashable {
    let tableID: UUID
    let columns: [UUID]
    let rows: IndexSet

    init?(table: DavisCore.Table, selection: GridSelection) {
        tableID = table.id
        columns = selection.columnSet(limit: table.columns.count).map { table.columns[$0].id }
        rows = selection.rowSet(limit: table.rowCount)
        guard !columns.isEmpty, !rows.isEmpty else { return nil }
    }

    func preview(in state: ProjectState, rule: PreparationRule) throws -> PreparationPreview {
        try state.previewPreparation(table: tableID, columns: columns, rows: rows, rule: rule)
    }
}

struct PreparationSheet: View {
    let selection: TablePreparationSelection
    let project: ProjectModel
    @Environment(\.dismiss) private var dismiss
    @State private var useRange = false
    @State private var minimum = ""
    @State private var maximum = ""
    @State private var applyError: String?

    var body: some View {
        let _ = project.revision
        let table = project.state.tables[selection.tableID]
        let result = Result { try selection.preview(in: project.state, rule: rule()) }
        let preview = try? result.get()
        VStack(alignment: .leading, spacing: DS.Space.m) {
            Text("Prepare Data").font(DS.Fonts.section)
            if let table {
                let names = table.columns.filter { selection.columns.contains($0.id) }.map(\.name)
                Text("\(table.name) · \(selection.rows.count) selected rows")
                    .font(DS.Fonts.body)
                Text(names.joined(separator: ", "))
                    .font(DS.Fonts.control)
                    .foregroundStyle(DS.secondaryLabel)
                    .lineLimit(2)
            }
            Picker("Rule", selection: $useRange) {
                Text("Missing values").tag(false)
                Text("Outside a range").tag(true)
            }
            .pickerStyle(.segmented)
            if useRange {
                HStack(spacing: DS.Space.m) {
                    TextField("Minimum", text: $minimum)
                        .accessibilityLabel("Minimum")
                    TextField("Maximum", text: $maximum)
                        .accessibilityLabel("Maximum")
                }
                Text("The minimum and maximum are kept. Use Missing values to mask blanks.")
                    .font(DS.Fonts.control)
                    .foregroundStyle(DS.secondaryLabel)
            }
            if let preview {
                summary(preview)
            } else if case .failure(let error) = result {
                Text(error.localizedDescription)
                    .font(DS.Fonts.control)
                    .foregroundStyle(DS.secondaryLabel)
            }
            Text("Only matching cells are masked. Original values and existing masks stay unchanged.")
                .font(DS.Fonts.control)
                .foregroundStyle(DS.secondaryLabel)
            if let applyError {
                Text(applyError).font(DS.Fonts.control).foregroundStyle(DS.systemRed)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Apply Masks") {
                    if let preview { apply(preview) }
                }
                .keyboardShortcut(.defaultAction)
                .disabled((preview?.newMaskCount ?? 0) == 0)
            }
        }
        .padding(DS.Space.xl)
        .frame(width: DS.Size.settingsWidth)
        .background(DS.windowBackground)
    }

    private func summary(_ preview: PreparationPreview) -> some View {
        let affected = preview.affectedRows
        return VStack(alignment: .leading, spacing: DS.Space.xs) {
            Text("\(preview.matchingRows.count) matching rows · \(affected.count) rows affected")
                .font(DS.Fonts.dataHeader)
            if affected.isEmpty {
                Text("No new masks to apply.")
                    .font(DS.Fonts.control)
            } else {
                let sample = affected.prefix(12).map { String($0 + 1) }.joined(separator: ", ")
                let labels = affected.count > 12 ? sample + ", …" : sample
                Text("\(preview.newMaskCount) new masks · Rows \(labels)")
                    .font(DS.Fonts.control)
                    .foregroundStyle(DS.secondaryLabel)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Space.m)
        .background(DS.controlBackground)
    }

    private func rule() throws -> PreparationRule {
        guard useRange else { return .missing }
        guard let lower = try? Double(minimum, format: .number),
            let upper = try? Double(maximum, format: .number)
        else { throw EditError(String(localized: "Enter a numeric minimum and maximum.")) }
        return .outsideRange(minimum: lower, maximum: upper)
    }

    private func apply(_ preview: PreparationPreview) {
        switch project.perform(String(localized: "Prepare Data"), { try $0.applyPreparation(preview) }) {
        case .success: dismiss()
        case .failure(let error): applyError = error.message
        }
    }
}

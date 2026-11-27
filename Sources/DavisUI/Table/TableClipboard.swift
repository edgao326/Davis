import DavisCore
import Foundation

enum TableClipboard {
    static func paste(
        _ input: [[String]], into state: inout ProjectState, table id: UUID,
        at origin: GridPoint, detectHeader: Bool
    ) throws {
        let width = input.map(\.count).max() ?? 0
        guard width > 0, origin.row >= 0, origin.column >= 0 else { return }
        while let table = state.tables[id], table.columns.count < origin.column + width {
            try state.addColumn(table: id)
        }
        var table = try state.tableOrThrow(id)
        let indices = origin.column..<(origin.column + width)
        guard indices.allSatisfy({ table.columns[$0].source == .user }) else {
            throw EditError("Calculated columns cannot be overwritten.")
        }
        let headers = detectHeader && origin.row == 0
            && indices.allSatisfy { !table.columns[$0].values.hasEntries() }
            ? header(in: input, width: width) : nil
        var rows = headers == nil ? input : Array(input.dropFirst())

        for (offset, index) in indices.enumerated() {
            if let title = headers?[offset], !title.isEmpty {
                let taken = Set(table.columns.enumerated().compactMap { $0.offset == index ? nil : $0.element.name })
                table.columns[index].name = Naming.unique(title, existing: taken)
            }
            if case .number = table.columns[index].values,
                !table.columns[index].values.hasEntries(),
                rows.contains(where: { row in
                    guard let value = row[safe: offset].map(trim), !value.isEmpty else { return false }
                    return Double(value) == nil
                }) {
                table.columns[index].values = .text(Array(repeating: "", count: table.rowCount))
            }
            if case .text = table.columns[index].values { continue }
            for row in rows.indices where rows[row].indices.contains(offset) {
                rows[row][offset] = trim(rows[row][offset])
            }
        }
        state.tables[id] = table
        try state.paste(table: id, at: (origin.row, origin.column), rows: rows)
    }

    private static func header(in rows: [[String]], width: Int) -> [String]? {
        guard let first = rows.first?.map(trim), first.count == width,
            first.contains(where: { !$0.isEmpty }), first.allSatisfy({ Double($0) == nil }),
            rows.dropFirst().contains(where: { $0.contains { Double(trim($0)) != nil } })
        else { return nil }
        return first
    }

    private static func trim(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

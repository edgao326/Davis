import AppKit
import DavisCore
import DavisNumerics
import Foundation

/// Bridges `Matrix` in `ProjectModel` to `GridContainerView` (UI §10).
/// Uses a compact one-line header showing column index and x coordinate,
/// without column roles or the trailing `+` cell.
public final class MatrixGridAdapter: GridAdapter {
    public let matrixID: UUID
    public let project: ProjectModel
    public let workspace: WorkspaceModel
    public weak var grid: GridContainerView?

    private var columnWidths: [Int: CGFloat] = [:]
    private var statsWork: DispatchWorkItem?

    public init(matrixID: UUID, project: ProjectModel, workspace: WorkspaceModel) {
        self.matrixID = matrixID
        self.project = project
        self.workspace = workspace
    }

    public var matrix: Matrix? { project.state.matrices[matrixID] }

    // MARK: - GridDataSource

    public var rowCount: Int { matrix?.rows ?? 0 }
    public var columnCount: Int { matrix?.columns ?? 0 }
    public var isCompactHeader: Bool { true }
    public var allowsAddColumn: Bool { false }

    public func header(_ column: Int) -> GridColumnHeader {
        let xCoord = xCoordinate(for: column)
        let coordText = CellFormatter.display(xCoord, format: .automatic(significant: 4))
        return GridColumnHeader(
            name: "\(column + 1)",
            meta: coordText,
            role: .none,
            isDerived: false,
            width: width(of: column))
    }

    public func xCoordinate(for column: Int) -> Double {
        guard let matrix else { return Double(column + 1) }
        if matrix.columns <= 1 { return matrix.xFrom }
        let t = Double(column) / Double(matrix.columns - 1)
        return matrix.xFrom + t * (matrix.xTo - matrix.xFrom)
    }

    public func text(row: Int, column: Int) -> String {
        guard let matrix, let value = matrix.value(row: row, column: column) else { return "" }
        return CellFormatter.display(value, format: matrix.format)
    }

    public func cellStyle(row: Int, column: Int) -> GridCellStyle {
        GridCellStyle(alignment: .trailing, masked: false, readOnly: false)
    }

    public func width(of column: Int) -> CGFloat {
        columnWidths[column] ?? DS.Size.gridColumn
    }

    // MARK: - GridDelegate

    public func grid(_ g: GridContainerView, commit text: String, row: Int, column: Int) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let value: Double
        if trimmed.isEmpty {
            value = .nan
        } else if let parsed = Double(trimmed.replacingOccurrences(of: "−", with: "-")) {
            value = parsed
        } else {
            workspace.hint = String(localized: "Enter a number.")
            return false
        }
        let id = matrixID
        let result = project.perform(
            String(localized: "Edit Cell"),
            coalesce: "matrix.edit.\(id).\(row).\(column)"
        ) { state in
            try state.setMatrixCell(matrix: id, row: row, column: column, value: value)
        }
        if case .success = result {
            workspace.hint = ""
            return true
        }
        return false
    }

    public func grid(_ g: GridContainerView, paste rows: [[String]], at origin: GridPoint) {
        guard !rows.isEmpty, let matrix else { return }
        let width = rows.map(\.count).max() ?? 0
        guard width > 0 else { return }
        let neededRows = max(matrix.rows, origin.row + rows.count)
        let neededCols = max(matrix.columns, origin.column + width)
        let id = matrixID
        _ = project.perform(String(localized: "Paste")) { state in
            if neededRows > matrix.rows || neededCols > matrix.columns {
                try state.setMatrixSize(matrix: id, rows: neededRows, columns: neededCols)
            }
            for (dr, line) in rows.enumerated() {
                for (dc, raw) in line.enumerated() {
                    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    let value: Double
                    if trimmed.isEmpty {
                        value = .nan
                    } else if let parsed = Double(
                        trimmed.replacingOccurrences(of: "−", with: "-"))
                    {
                        value = parsed
                    } else {
                        continue
                    }
                    try state.setMatrixCell(
                        matrix: id, row: origin.row + dr, column: origin.column + dc,
                        value: value)
                }
            }
        }
    }

    public func gridDeleteSelection(_ g: GridContainerView) {
        guard let matrix else { return }
        let cells = selectedPoints(in: g.selection, matrix: matrix)
        guard !cells.isEmpty else { return }
        let id = matrixID
        _ = project.perform(String(localized: "Clear Cells")) { state in
            for point in cells {
                try state.setMatrixCell(
                    matrix: id, row: point.row, column: point.column, value: .nan)
            }
        }
    }

    public func gridSelectionChanged(_ g: GridContainerView) {
        workspace.matrixSelection = g.selection
        scheduleStatistics(for: g.selection)
    }

    public func grid(_ g: GridContainerView, resize column: Int, to width: CGFloat) {
        columnWidths[column] = max(DS.Size.gridColumnMin, width)
        g.reloadData()
    }

    public func gridAddColumn(_ g: GridContainerView) {}

    public func copyText(of selection: GridSelection) -> String {
        guard let matrix else { return "" }
        let bounds = selectionBounds(selection, matrix: matrix)
        guard !bounds.rows.isEmpty, !bounds.columns.isEmpty else { return "" }
        let rows = bounds.rows.map { r in
            bounds.columns.map { c in
                let value = matrix.value(row: r, column: c) ?? .nan
                let cell = value.isNaN ? "" : CellFormatter.editable(value, format: matrix.format)
                return GridClipboard.quote(cell)
            }.joined(separator: "\t")
        }
        return rows.joined(separator: "\n")
    }

    // MARK: - Matrix operations

    @discardableResult
    public func transpose() -> Bool {
        let id = matrixID
        let outcome = project.perform(String(localized: "Transpose")) {
            try $0.transpose(matrix: id)
        }
        if case .success = outcome { return true }
        return false
    }

    @discardableResult
    public func mirrorHorizontally() -> Bool {
        let id = matrixID
        let outcome = project.perform(String(localized: "Mirror Horizontally")) {
            try $0.mirrorHorizontally(matrix: id)
        }
        if case .success = outcome { return true }
        return false
    }

    @discardableResult
    public func mirrorVertically() -> Bool {
        let id = matrixID
        let outcome = project.perform(String(localized: "Mirror Vertically")) {
            try $0.mirrorVertically(matrix: id)
        }
        if case .success = outcome { return true }
        return false
    }

    @discardableResult
    public func invert() -> Bool {
        let id = matrixID
        let outcome = project.perform(String(localized: "Invert")) {
            try $0.invert(matrix: id)
        }
        if case .success = outcome { return true }
        return false
    }

    @discardableResult
    public func determinant() -> Bool {
        let id = matrixID
        let outcome = project.perform(String(localized: "Determinant")) { state in
            let value = try state.determinant(matrix: id)
            let name = state.matrices[id]?.name ?? ""
            let result = AnalysisResult(
                title: String(localized: "Determinant"),
                parameters: [ParameterResult(name: "det", value: value, error: .nan)],
                statistics: [:],
                message: "")
            let cardTitle = "Determinant of \(name)"
            let card = ResultCard(title: cardTitle, result: result, createdAt: Date())
            if let index = state.results.firstIndex(where: { $0.title == cardTitle }) {
                state.results[index] = card
            } else {
                state.results.append(card)
            }
        }
        if case .success = outcome {
            workspace.panelVisible = true
            return true
        }
        return false
    }

    @discardableResult
    public func convertToTable() -> UUID? {
        let id = matrixID
        var tableID: UUID?
        let outcome = project.perform(String(localized: "Convert to Table")) { state in
            tableID = try state.matrixToTable(matrix: id)
        }
        guard case .success = outcome, let created = tableID else { return nil }
        workspace.pruneTabs(state: project.state)
        workspace.open(.table(created), state: project.state)
        return created
    }

    // MARK: - Selection helpers

    private func scheduleStatistics(for selection: GridSelection) {
        statsWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let matrix = self.matrix else { return }
            let points = self.selectedPoints(in: selection, matrix: matrix)
            let numbers = points.compactMap { p -> Double? in
                guard let value = matrix.value(row: p.row, column: p.column), !value.isNaN else { return nil }
                return value
            }
            if numbers.count > 1 {
                self.workspace.selectionStats = SelectionStatistics(values: numbers)
            } else {
                self.workspace.selectionStats = nil
            }
        }
        statsWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(150), execute: work)
    }

    private func selectionBounds(
        _ selection: GridSelection, matrix: Matrix
    ) -> (rows: [Int], columns: [Int]) {
        guard matrix.rows > 0, matrix.columns > 0,
            matrix.values.count / matrix.columns == matrix.rows,
            matrix.values.count % matrix.columns == 0
        else { return ([], []) }
        switch selection {
        case .cells(let a, let b):
            let r0 = max(0, min(a.row, b.row))
            let r1 = min(matrix.rows - 1, max(a.row, b.row))
            let c0 = max(0, min(a.column, b.column))
            let c1 = min(matrix.columns - 1, max(a.column, b.column))
            guard r0 <= r1, c0 <= c1 else { return ([], []) }
            return (Array(r0...r1), Array(c0...c1))
        case .columns(let set, _):
            let cols = set.filter { $0 >= 0 && $0 < matrix.columns }.sorted()
            return (Array(0..<matrix.rows), cols)
        case .rows(let set, _):
            let rows = set.filter { $0 >= 0 && $0 < matrix.rows }.sorted()
            return (rows, Array(0..<matrix.columns))
        case .all:
            return (Array(0..<matrix.rows), Array(0..<matrix.columns))
        }
    }

    private func selectedPoints(in selection: GridSelection, matrix: Matrix) -> [GridPoint] {
        let bounds = selectionBounds(selection, matrix: matrix)
        var points: [GridPoint] = []
        points.reserveCapacity(bounds.rows.count * bounds.columns.count)
        for r in bounds.rows {
            for c in bounds.columns {
                points.append(GridPoint(row: r, column: c))
            }
        }
        return points
    }
}

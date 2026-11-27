import Foundation

/// The spreadsheet selection (architecture §10, UI §7): a rectangular range
/// with one active cell, column selections from header clicks, row selections
/// from gutter clicks, or the whole grid.
public enum GridSelection: Equatable {
    /// A rectangular cell range: `anchor` is where the drag started,
    /// `active` the moving end (the cell typing/editing acts on).
    case cells(anchor: GridPoint, active: GridPoint)
    /// Columns selected by clicking headers; ⌘-click toggles members.
    case columns(Set<Int>, active: Int)
    /// Rows selected by clicking the gutter.
    case rows(Set<Int>, active: Int)
    /// Everything (corner click, ⌘A).
    case all

    /// The cell in-place editing and typing act on.
    public var activeCell: GridPoint? {
        switch self {
        case .cells(_, let active): return active
        case .columns(_, let active): return GridPoint(row: 0, column: active)
        case .rows(_, let active): return GridPoint(row: active, column: 0)
        case .all: return GridPoint(row: 0, column: 0)
        }
    }

    /// Selected column indexes within `limit`.
    public func columnSet(limit: Int) -> IndexSet {
        switch self {
        case .cells(let anchor, let active):
            return IndexSet(Self.clippedRange(anchor.column, active.column, limit: limit))
        case .columns(let set, _):
            return IndexSet(set.filter { $0 >= 0 && $0 < limit })
        case .rows, .all:
            return IndexSet(0..<limit)
        }
    }

    /// Selected row indexes within `limit`.
    public func rowSet(limit: Int) -> IndexSet {
        switch self {
        case .cells(let anchor, let active):
            return IndexSet(Self.clippedRange(anchor.row, active.row, limit: limit))
        case .columns, .all:
            return IndexSet(0..<limit)
        case .rows(let set, _):
            return IndexSet(set.filter { $0 >= 0 && $0 < limit })
        }
    }

    /// The bounding rect (for drawing the fill) given the grid's size.
    public func bounds(rows: Int, columns: Int) -> (rows: Range<Int>, columns: Range<Int>) {
        switch self {
        case .cells(let anchor, let active):
            return (Self.clippedRange(anchor.row, active.row, limit: rows),
                Self.clippedRange(anchor.column, active.column, limit: columns))
        case .columns(let set, _):
            let valid = set.filter { $0 >= 0 && $0 < columns }
            guard let lo = valid.min(), let hi = valid.max() else { return (0..<0, 0..<0) }
            return (0..<rows, lo..<(hi + 1))
        case .rows(let set, _):
            let valid = set.filter { $0 >= 0 && $0 < rows }
            guard let lo = valid.min(), let hi = valid.max() else { return (0..<0, 0..<0) }
            return (lo..<(hi + 1), 0..<columns)
        case .all:
            return (0..<rows, 0..<columns)
        }
    }

    private static func clippedRange(_ a: Int, _ b: Int, limit: Int) -> Range<Int> {
        let lower = max(0, min(a, b))
        let upper = min(limit - 1, max(a, b))
        guard lower <= upper else { return 0..<0 }
        return lower..<(upper + 1)
    }

    func highlights(column: Int) -> Bool {
        if case .cells(let anchor, let active) = self {
            return (min(anchor.column, active.column)...max(anchor.column, active.column)).contains(column)
        }
        return contains(column: column)
    }

    func highlights(row: Int) -> Bool {
        if case .cells(let anchor, let active) = self {
            return (min(anchor.row, active.row)...max(anchor.row, active.row)).contains(row)
        }
        return contains(row: row)
    }

    /// Whether `column` is fully selected (header highlighting).
    public func contains(column: Int) -> Bool {
        switch self {
        case .columns(let set, _): return set.contains(column)
        case .all: return true
        case .cells, .rows: return false
        }
    }

    /// Whether `row` is fully selected (gutter highlighting).
    public func contains(row: Int) -> Bool {
        switch self {
        case .rows(let set, _): return set.contains(row)
        case .all: return true
        case .cells, .columns: return false
        }
    }

    // MARK: - Mouse

    /// Plain click on a cell: collapse to the single cell.
    public func clicked(_ point: GridPoint) -> GridSelection {
        .cells(anchor: point, active: point)
    }

    /// Shift-click: extend the rectangle, keeping the anchor.
    public func extended(to point: GridPoint, rows: Int, columns: Int) -> GridSelection {
        let p = clamped(point, rows: rows, columns: columns)
        switch self {
        case .cells(let anchor, _):
            return .cells(anchor: anchor, active: p)
        case .columns(let set, _):
            // Shift after a header click selects the column range.
            let start = set.max() ?? p.column
            let lo = min(start, p.column)
            return .columns(Set(lo...p.column), active: p.column)
        case .rows(let set, _):
            let start = set.max() ?? p.row
            let lo = min(start, p.row)
            return .rows(Set(lo...p.row), active: p.row)
        case .all:
            return .cells(anchor: GridPoint(row: 0, column: 0), active: p)
        }
    }

    /// ⌘-click on a column header: toggle its membership.
    public func toggled(column: Int) -> GridSelection {
        switch self {
        case .columns(var set, _):
            if set.contains(column) {
                set.remove(column)
                return set.isEmpty ? .columns([], active: column) : .columns(set, active: column)
            }
            set.insert(column)
            return .columns(set, active: column)
        case .all:
            return .columns([column], active: column)
        default:
            return .columns([column], active: column)
        }
    }

    /// ⌘-click on the row gutter.
    public func toggled(row: Int) -> GridSelection {
        switch self {
        case .rows(var set, _):
            if set.contains(row) {
                set.remove(row)
                return set.isEmpty ? .rows([], active: row) : .rows(set, active: row)
            }
            set.insert(row)
            return .rows(set, active: row)
        case .all:
            return .rows([row], active: row)
        default:
            return .rows([row], active: row)
        }
    }

    /// Header click: select the column (or extend/toggle with modifiers).
    public func columnClicked(_ column: Int, shift: Bool, command: Bool) -> GridSelection {
        if command { return toggled(column: column) }
        if shift, case .columns(let set, _) = self {
            let start = set.max() ?? column
            let lo = min(start, column)
            return .columns(Set(lo...column), active: column)
        }
        return .columns([column], active: column)
    }

    /// Gutter click: select the row.
    public func rowClicked(_ row: Int, shift: Bool, command: Bool) -> GridSelection {
        if command { return toggled(row: row) }
        if shift, case .rows(let set, _) = self {
            let start = set.max() ?? row
            let lo = min(start, row)
            return .rows(Set(lo...row), active: row)
        }
        return .rows([row], active: row)
    }

    // MARK: - Keyboard

    /// Arrow-key move of the active cell; `extend` keeps the anchor.
    public func moved(
        dRow: Int, dColumn: Int, extend: Bool,
        rows: Int, columns: Int
    ) -> GridSelection {
        let current = activeCell ?? GridPoint(row: 0, column: 0)
        let target = clamped(
            GridPoint(row: current.row + dRow, column: current.column + dColumn),
            rows: rows, columns: columns)
        if extend {
            return extended(to: target, rows: rows, columns: columns)
        }
        return .cells(anchor: target, active: target)
    }

    /// ⌘-arrow: jump to the edge of the data (`hasValue` per direction).
    public func jumped(
        dRow: Int, dColumn: Int, rows: Int, columns: Int,
        hasValue: (GridPoint) -> Bool
    ) -> GridSelection {
        var current = activeCell ?? GridPoint(row: 0, column: 0)
        var next = GridPoint(row: current.row + dRow, column: current.column + dColumn)
        var lastValue = current
        var sawValue = hasValue(current)
        while next.row >= 0, next.row < rows, next.column >= 0, next.column < columns {
            if hasValue(next) {
                lastValue = next
                sawValue = true
            } else if sawValue {
                // Jump stops at the last non-empty cell before the gap.
                return .cells(anchor: lastValue, active: lastValue)
            } else {
                lastValue = next
            }
            current = next
            next = GridPoint(row: current.row + dRow, column: current.column + dColumn)
        }
        let edge =
            sawValue
            ? lastValue
            : GridPoint(
                row: dRow == 0 ? current.row : (dRow > 0 ? rows - 1 : 0),
                column: dColumn == 0 ? current.column : (dColumn > 0 ? columns - 1 : 0))
        return .cells(anchor: edge, active: edge)
    }

    private func clamped(_ point: GridPoint, rows: Int, columns: Int) -> GridPoint {
        GridPoint(
            row: min(max(point.row, 0), max(rows - 1, 0)),
            column: min(max(point.column, 0), max(columns - 1, 0)))
    }
}

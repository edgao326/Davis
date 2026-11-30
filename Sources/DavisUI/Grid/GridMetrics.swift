import Foundation

/// Column x-offsets, row ↔ y mapping, visible-range and hit testing for the
/// grid (architecture §10). Pure geometry, tested without a window.
public struct GridMetrics {
    /// X offset of each column's left edge (prefix sums), `columns.count + 1`
    /// entries; the last is the content width.
    public private(set) var offsets: [CGFloat] = [0]
    public var rowHeight: CGFloat = 22
    public var rowCount: Int = 0

    public init(rowHeight: CGFloat = 22) {
        self.rowHeight = rowHeight
    }

    /// Rebuilds offsets from column widths.
    public mutating func setColumns(widths: [CGFloat]) {
        offsets = [0]
        offsets.reserveCapacity(widths.count + 1)
        for width in widths {
            offsets.append((offsets.last ?? 0) + width)
        }
    }

    public var columnCount: Int { offsets.count - 1 }
    public var contentWidth: CGFloat { offsets.last ?? 0 }
    public var contentHeight: CGFloat { rowHeight * CGFloat(rowCount) }
    public var contentSize: CGSize { CGSize(width: contentWidth, height: contentHeight) }

    /// The row containing `y` (0-based), or nil outside the content.
    public func row(at y: CGFloat) -> Int? {
        guard rowHeight.isFinite, rowHeight > 0, y >= 0,
            let row = Int(exactly: (y / rowHeight).rounded(.towardZero))
        else { return nil }
        return row < rowCount ? row : nil
    }

    /// The y range of `row` in document coordinates.
    public func rect(forRow row: Int) -> CGRect {
        CGRect(x: 0, y: CGFloat(row) * rowHeight, width: contentWidth, height: rowHeight)
    }

    /// The column containing `x`, or nil outside the content.
    public func column(at x: CGFloat) -> Int? {
        guard x >= 0, x < contentWidth else { return nil }
        // offsets is sorted; find the last offset ≤ x.
        var low = 0
        var high = columnCount
        while low < high {
            let mid = (low + high) / 2
            if offsets[mid + 1] <= x { low = mid + 1 } else { high = mid }
        }
        return low < columnCount ? low : nil
    }

    /// The x range of `column` in document coordinates.
    public func rect(forColumn column: Int) -> CGRect {
        guard column >= 0, column < columnCount else { return .zero }
        return CGRect(
            x: offsets[column], y: 0,
            width: offsets[column + 1] - offsets[column], height: contentHeight)
    }

    /// The document rect of one cell.
    public func rect(row: Int, column: Int) -> CGRect {
        guard column >= 0, column < columnCount else { return .zero }
        return CGRect(
            x: offsets[column], y: CGFloat(row) * rowHeight,
            width: offsets[column + 1] - offsets[column], height: rowHeight)
    }

    /// Rows intersecting `rect` (inclusive bounds).
    public func visibleRows(in rect: CGRect) -> Range<Int> {
        guard rowHeight.isFinite, rowHeight > 0, rowCount > 0, !rect.isNull,
            rect.minY.isFinite, rect.maxY.isFinite,
            let first = Int(exactly: max(0, (rect.minY / rowHeight).rounded(.towardZero))),
            rect.maxY / rowHeight > -1
        else { return 0..<0 }
        let last = min(rowCount - 1, Int(exactly: (rect.maxY / rowHeight).rounded(.towardZero)) ?? (rowCount - 1))
        guard last >= first else { return 0..<0 }
        return first..<(last + 1)
    }

    /// Columns intersecting `rect`.
    public func visibleColumns(in rect: CGRect) -> Range<Int> {
        guard columnCount > 0 else { return 0..<0 }
        var first = columnCount
        for c in 0..<columnCount where offsets[c + 1] > rect.minX {
            first = c
            break
        }
        var last = first
        for c in first..<columnCount where offsets[c] < rect.maxX {
            last = c
        }
        guard first < columnCount, last >= first else { return 0..<0 }
        return first..<(last + 1)
    }

    /// The cell under a document point.
    public func cell(at point: CGPoint) -> GridPoint? {
        guard let row = row(at: point.y), let column = column(at: point.x) else {
            return nil
        }
        return GridPoint(row: row, column: column)
    }

    /// The column whose right edge is within `tolerance` of `x` (resize hit).
    /// Returns the index of the column to resize — the one *left* of the edge.
    public func resizeColumn(at x: CGFloat, tolerance: CGFloat) -> Int? {
        for c in 0..<columnCount where abs(offsets[c + 1] - x) <= tolerance {
            return c
        }
        return nil
    }
}

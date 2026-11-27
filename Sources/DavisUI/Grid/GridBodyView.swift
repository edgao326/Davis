import AppKit

/// The grid body: cells, selection, editor. (architecture §10)
final class GridBodyView: NSView {
    weak var grid: GridContainerView?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { nil }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .table }

    override func accessibilityLabel() -> String? {
        guard let source = grid?.dataSource else {
            return String(localized: "Data grid")
        }
        return String(
            localized: "Data grid, \(source.rowCount) rows by \(source.columnCount) columns")
    }

    override func accessibilityValue() -> Any? {
        guard let grid, let source = grid.dataSource,
            let active = grid.selection.activeCell,
            active.column >= 0, active.column < source.columnCount,
            active.row >= 0, active.row < source.rowCount
        else { return nil }
        let colName = source.header(active.column).name
        let text = source.text(row: active.row, column: active.column)
        let spoken = text.isEmpty ? String(localized: "empty") : text
        return String(localized: "\(colName), row \(active.row + 1), \(spoken)")
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let grid, let source = grid.dataSource else {
            DS.NSColors.textBackground.setFill()
            dirtyRect.fill()
            return
        }
        let metrics = grid.metrics
        DS.NSColors.textBackground.setFill()
        dirtyRect.fill()
        // Generated columns retain their quiet fill below selection and grid lines.
        DS.NSColors.gridReadOnlyFill.setFill()
        if source.rowCount > 0 {
            for c in metrics.visibleColumns(in: dirtyRect)
            where source.cellStyle(row: 0, column: c).readOnly {
                CGRect(x: metrics.offsets[c], y: dirtyRect.minY,
                       width: metrics.offsets[c + 1] - metrics.offsets[c],
                       height: dirtyRect.height).fill()
            }
        }
        // Selection fill below the cell content (per strip so discontiguous
        // ⌘-selections do not paint the cells between).
        DS.NSColors.gridSelectionFill.setFill()
        switch grid.selection {
        case .cells:
            let bounds = grid.selection.bounds(
                rows: source.rowCount, columns: source.columnCount)
            if !bounds.rows.isEmpty, !bounds.columns.isEmpty {
                let rect = CGRect(
                    x: metrics.offsets[bounds.columns.lowerBound],
                    y: CGFloat(bounds.rows.lowerBound) * metrics.rowHeight,
                    width: metrics.offsets[bounds.columns.upperBound]
                        - metrics.offsets[bounds.columns.lowerBound],
                    height: CGFloat(bounds.rows.count) * metrics.rowHeight)
                rect.intersection(dirtyRect).fill()
            }
        case .columns(let set, _):
            for c in set where c >= 0 && c < source.columnCount {
                CGRect(
                    x: metrics.offsets[c], y: 0,
                    width: metrics.offsets[c + 1] - metrics.offsets[c],
                    height: metrics.contentHeight
                ).intersection(dirtyRect).fill()
            }
        case .rows(let set, _):
            for r in set where r >= 0 && r < source.rowCount {
                CGRect(
                    x: 0, y: CGFloat(r) * metrics.rowHeight,
                    width: metrics.contentWidth, height: metrics.rowHeight
                ).intersection(dirtyRect).fill()
            }
        case .all:
            dirtyRect.fill()
        }
        drawCells(dirtyRect, source: source, metrics: metrics)
        drawActiveCell(source: source, metrics: metrics)
    }

    private func drawCells(
        _ dirtyRect: NSRect, source: GridDataSource, metrics: GridMetrics
    ) {
        let rows = metrics.visibleRows(in: dirtyRect)
        let columns = metrics.visibleColumns(in: dirtyRect)
        // Hairline grid.
        DS.NSColors.gridLine.setStroke()
        let lines = NSBezierPath()
        for c in columns {
            let x = metrics.offsets[c + 1] - 0.5
            lines.move(to: CGPoint(x: x, y: dirtyRect.minY))
            lines.line(to: CGPoint(x: x, y: dirtyRect.maxY))
        }
        for r in rows {
            let y = CGFloat(r + 1) * metrics.rowHeight - 0.5
            lines.move(to: CGPoint(x: dirtyRect.minX, y: y))
            lines.line(to: CGPoint(x: dirtyRect.maxX, y: y))
        }
        lines.lineWidth = 1
        lines.stroke()
        let numeric = NSMutableParagraphStyle()
        numeric.alignment = .right
        for r in rows {
            for c in columns {
                let rect = metrics.rect(row: r, column: c)
                if grid?.editingCell == GridPoint(row: r, column: c) {
                    DS.NSColors.textBackground.setFill()
                    rect.fill()
                    continue
                }
                let style = source.cellStyle(row: r, column: c)
                let text = source.text(row: r, column: c)
                if !text.isEmpty {
                    // Keep the full font line height; the old double inset clipped digits.
                    let lineHeight = ceil(DS.NSFonts.data.ascender - DS.NSFonts.data.descender
                        + DS.NSFonts.data.leading)
                    let textRect = CGRect(
                        x: rect.minX + DS.Size.gridCellPadding,
                        y: rect.midY - lineHeight / 2,
                        width: max(0, rect.width - DS.Size.gridCellPadding * 2),
                        height: lineHeight)
                    text.draw(
                        in: textRect,
                        withAttributes: [
                            .font: DS.NSFonts.data,
                            .foregroundColor: style.masked
                                ? DS.NSColors.tertiaryLabel : DS.NSColors.label,
                            .paragraphStyle: style.alignment == .trailing
                                ? numeric : .default,
                        ])
                }
                if style.masked {
                    DS.NSColors.tertiaryLabel.setStroke()
                    let slash = NSBezierPath()
                    slash.move(to: CGPoint(x: rect.minX, y: rect.minY))
                    slash.line(to: CGPoint(x: rect.maxX, y: rect.maxY))
                    slash.lineWidth = 1
                    slash.stroke()
                }
            }
        }
    }

    private func drawActiveCell(source: GridDataSource, metrics: GridMetrics) {
        guard let grid, let active = grid.selection.activeCell,
            active.row < source.rowCount, active.column < source.columnCount
        else { return }
        let rect = metrics.rect(row: active.row, column: active.column)
        DS.NSColors.accent.setStroke()
        let width = grid.editingCell == active ? DS.Size.gridEditingBorder : DS.Size.gridSelectionBorder
        let outline = NSBezierPath(rect: rect.insetBy(dx: width / 2, dy: width / 2))
        outline.lineWidth = width
        outline.stroke()
    }
}

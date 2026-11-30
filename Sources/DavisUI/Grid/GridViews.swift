import AppKit
import Foundation

/// The select-all square at the grid's top-left (architecture §10).
final class GridCornerView: NSView {
    weak var grid: GridContainerView?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        DS.NSColors.gridHeaderFill.setFill()
        bounds.fill()
        DS.NSColors.separator.setStroke()
        NSBezierPath(rect: bounds).lineWidth = 1
        let path = NSBezierPath()
        path.move(to: CGPoint(x: bounds.maxX - 0.5, y: 0))
        path.line(to: CGPoint(x: bounds.maxX - 0.5, y: bounds.maxY))
        path.move(to: CGPoint(x: 0, y: bounds.minY + 0.5))
        path.line(to: CGPoint(x: bounds.maxX, y: bounds.minY + 0.5))
        DS.NSColors.separator.setStroke()
        path.lineWidth = 1
        path.stroke()
    }

    override func mouseDown(with event: NSEvent) {
        grid?.selectAll()
    }
}

/// Column headers (architecture §10): role bar, name, meta line, optional
/// comment, the `ƒ` mark, the trailing `＋` cell, and resize-edge dragging.
/// Its content is offset horizontally with the body's scroll position.
final class GridHeaderView: NSView {
    weak var grid: GridContainerView?
    /// The body's horizontal scroll offset.
    var offsetX: CGFloat = 0 { didSet { needsDisplay = true } }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { nil }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let grid, let source = grid.dataSource else { return }
        DS.NSColors.gridHeaderFill.setFill()
        bounds.fill()
        let metrics = grid.metrics
        let columns = source.columnCount
        for c in max(0, metrics.column(at: offsetX) ?? 0)..<columns {
            let rect = metrics.rect(forColumn: c)
            guard rect.maxX >= offsetX else { continue }
            if rect.minX > offsetX + bounds.width { break }
            drawColumn(c, in: CGRect(
                x: rect.minX - offsetX, y: bounds.minY, width: rect.width, height: bounds.height))
        }
        if source.allowsAddColumn {
            drawAddColumn(in: addColumnRect)
        }
        // Bottom separator.
        DS.NSColors.separator.setStroke()
        let line = NSBezierPath()
        line.move(to: CGPoint(x: 0, y: bounds.maxY - 0.5))
        line.line(to: CGPoint(x: bounds.maxX, y: bounds.maxY - 0.5))
        line.lineWidth = 1
        line.stroke()
    }

    private func drawColumn(_ column: Int, in rect: CGRect) {
        guard let grid, let source = grid.dataSource else { return }
        let header = source.header(column)
        if grid.selection.highlights(column: column) {
            DS.NSColors.gridHeaderSelectionFill.setFill()
            rect.fill()
        }
        if !source.isCompactHeader {
            // 2 pt role bar.
            DS.NSColors.roleColor(header.role).setFill()
            CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: DS.Size.roleBar).fill()
        }
        // Right separator.
        DS.NSColors.gridLine.setStroke()
        let sep = NSBezierPath()
        sep.move(to: CGPoint(
            x: rect.maxX - 0.5, y: rect.minY + (source.isCompactHeader ? 0 : DS.Size.roleBar)))
        sep.line(to: CGPoint(x: rect.maxX - 0.5, y: rect.maxY))
        sep.lineWidth = 1
        sep.stroke()
        if source.isCompactHeader {
            drawCompactHeader(header, in: rect)
            return
        }
        var nameRect = rect.insetBy(dx: DS.Size.gridCellPadding, dy: 0)
        nameRect.origin.y = DS.Space.xs
        nameRect.size.height = DS.Size.gridHeaderNameLine
        var name = header.name
        if header.isDerived { name += "  ƒ" }
        name.draw(
            in: nameRect,
            withAttributes: [
                .font: DS.NSFonts.dataHeader,
                .foregroundColor: DS.NSColors.label,
            ])
        var metaRect = nameRect
        metaRect.origin.y = nameRect.maxY
        metaRect.size.height = DS.Size.gridHeaderMetaLine
        header.meta.draw(
            in: metaRect,
            withAttributes: [
                .font: DS.NSFonts.dataMeta,
                .foregroundColor: DS.NSColors.secondaryLabel,
            ])
        if source.showsComments {
            drawSupplement(header, after: metaRect)
        }
    }

    private func drawSupplement(_ header: GridColumnHeader, after meta: CGRect) {
        var line = meta
        let fields = [
            (String(localized: "Unit"), header.unit),
            (String(localized: "Long Name"), header.longName),
            (String(localized: "Comment"), header.comment),
        ]
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        for (label, value) in fields {
            line.origin.y = line.maxY
            guard !value.isEmpty else { continue }
            "\(label): \(value)".draw(
                in: line,
                withAttributes: [
                    .font: DS.NSFonts.dataMeta,
                    .foregroundColor: DS.NSColors.secondaryLabel,
                    .paragraphStyle: style,
                ])
        }
    }

    private func drawCompactHeader(_ header: GridColumnHeader, in rect: CGRect) {
        let headerRect = CGRect(
            x: rect.minX, y: 0, width: rect.width, height: bounds.height)
        let inset = headerRect.insetBy(dx: DS.Size.gridCellPadding, dy: 0)
        let nameText = NSAttributedString(
            string: header.name,
            attributes: [
                .font: DS.NSFonts.dataHeader,
                .foregroundColor: DS.NSColors.label,
            ])
        let nameSize = nameText.size()
        nameText.draw(
            at: CGPoint(x: inset.minX, y: headerRect.midY - nameSize.height / 2))
        if !header.meta.isEmpty {
            let metaText = NSAttributedString(
                string: header.meta,
                attributes: [
                    .font: DS.NSFonts.dataMeta,
                    .foregroundColor: DS.NSColors.secondaryLabel,
                ])
            let metaSize = metaText.size()
            let metaX = max(inset.minX + nameSize.width + DS.Space.xs, inset.maxX - metaSize.width)
            if metaX < inset.maxX {
                metaText.draw(
                    in: CGRect(
                        x: metaX, y: headerRect.midY - metaSize.height / 2,
                        width: inset.maxX - metaX, height: metaSize.height))
            }
        }
    }

    /// The `＋` cell right after the last column (document coordinates).
    var addColumnRect: CGRect {
        guard let grid else { return .zero }
        return CGRect(
            x: grid.metrics.contentWidth - offsetX, y: 0,
            width: DS.Size.gridAddColumn, height: bounds.height)
    }

    private func drawAddColumn(in rect: CGRect) {
        DS.NSColors.gridHeaderFill.setFill()
        rect.fill()
        DS.NSColors.separator.setStroke()
        let sep = NSBezierPath()
        sep.move(to: CGPoint(x: rect.minX + 0.5, y: 0))
        sep.line(to: CGPoint(x: rect.minX + 0.5, y: rect.maxY))
        sep.lineWidth = 1
        sep.stroke()
        let text = NSAttributedString(
            string: "＋",
            attributes: [
                .font: DS.NSFonts.icon,
                .foregroundColor: DS.NSColors.secondaryLabel,
            ])
        let size = text.size()
        text.draw(
            at: CGPoint(
                x: rect.midX - size.width / 2,
                y: rect.midY - size.height / 2))
    }

    override func mouseDown(with event: NSEvent) {
        guard let grid else { return }
        let local = convert(event.locationInWindow, from: nil)
        if grid.dataSource?.allowsAddColumn == true, addColumnRect.contains(local) {
            grid.delegate?.gridAddColumn(grid)
            return
        }
        let docX = local.x + offsetX
        if let edge = grid.metrics.resizeColumn(at: docX, tolerance: DS.Space.xs) {
            trackResize(edge, from: event)
            return
        }
        guard let column = grid.metrics.column(at: docX) else { return }
        grid.selectColumn(
            column, shift: event.modifierFlags.contains(.shift),
            command: event.modifierFlags.contains(.command))
    }

    private func trackResize(_ column: Int, from event: NSEvent) {
        guard let grid else { return }
        var current = event
        while true {
            guard
                let next = window?.nextEvent(
                    matching: [.leftMouseDragged, .leftMouseUp])
            else { return }
            current = next
            let local = convert(current.locationInWindow, from: nil)
            let docX = local.x + offsetX
            if current.type == .leftMouseUp {
                let left = grid.metrics.offsets[column]
                grid.delegate?.grid(
                    grid, resize: column,
                    to: max(DS.Size.gridColumnMin, docX - left))
                return
            }
        }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard let grid else { return nil }
        let local = convert(event.locationInWindow, from: nil)
        if addColumnRect.contains(local) {
            return grid.delegate?.grid(grid, menuFor: .addColumn)
        }
        guard let column = grid.metrics.column(at: local.x + offsetX) else { return nil }
        if !grid.selection.contains(column: column) {
            grid.selectColumn(column, shift: false, command: false)
        }
        return grid.delegate?.grid(grid, menuFor: .header(column: column))
    }
}

/// The row-number gutter (architecture §10): right-aligned numbers in
/// `dataMeta`, offset vertically with the body's scroll position.
final class GridGutterView: NSView {
    weak var grid: GridContainerView?
    var offsetY: CGFloat = 0 { didSet { needsDisplay = true } }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { nil }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let grid, grid.dataSource != nil else { return }
        DS.NSColors.gridHeaderFill.setFill()
        bounds.fill()
        let metrics = grid.metrics
        let rows = metrics.visibleRows(in: CGRect(x: 0, y: offsetY, width: bounds.width, height: bounds.height))
        guard !rows.isEmpty else { return }
        for r in rows {
            let rect = metrics.rect(forRow: r)
                .offsetBy(dx: 0, dy: -offsetY)
                .intersection(bounds)
            let highlighted = grid.selection.highlights(row: r)
            if highlighted {
                DS.NSColors.gridHeaderSelectionFill.setFill()
                rect.fill()
            }
            var textRect = rect.insetBy(dx: DS.Size.gridCellPadding, dy: 0)
            textRect.origin.y += 4
            "\(r + 1)".draw(
                in: textRect,
                withAttributes: [
                    .font: DS.NSFonts.dataMeta,
                    .foregroundColor: highlighted ? DS.NSColors.label : DS.NSColors.secondaryLabel,
                    .paragraphStyle: rightAligned,
                ])
            DS.NSColors.gridLine.setStroke()
            let sep = NSBezierPath()
            sep.move(to: CGPoint(x: 0, y: rect.maxY - 0.5))
            sep.line(to: CGPoint(x: bounds.maxX, y: rect.maxY - 0.5))
            sep.lineWidth = 1
            sep.stroke()
        }
        DS.NSColors.separator.setStroke()
        let right = NSBezierPath()
        right.move(to: CGPoint(x: bounds.maxX - 0.5, y: 0))
        right.line(to: CGPoint(x: bounds.maxX - 0.5, y: bounds.maxY))
        right.lineWidth = 1
        right.stroke()
    }

    private var rightAligned: NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.alignment = .right
        return style
    }

    override func mouseDown(with event: NSEvent) {
        guard let grid else { return }
        let local = convert(event.locationInWindow, from: nil)
        guard let row = grid.metrics.row(at: local.y + offsetY) else { return }
        grid.selectRow(
            row, shift: event.modifierFlags.contains(.shift),
            command: event.modifierFlags.contains(.command))
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard let grid else { return nil }
        let local = convert(event.locationInWindow, from: nil)
        guard let row = grid.metrics.row(at: local.y + offsetY) else { return nil }
        if !grid.selection.contains(row: row) {
            grid.selectRow(row, shift: false, command: false)
        }
        return grid.delegate?.grid(grid, menuFor: .gutter(row: row))
    }
}

/// The document view inside the scroll view: draws the selection fill, grid
/// hairlines, the visible cells (numbers right-aligned, masked in tertiary
/// with a diagonal hairline, generated cells on `gridReadOnlyFill`) and the
/// 2 pt active-cell outline.

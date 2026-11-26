import AppKit
import Foundation

/// The body's mouse and keyboard handling (UI §7, §16 grid keys): click
/// selects and drags extend, double-click or typing edits, arrows move,
/// ⇧ extends, ⌘-arrows jump to the data edge, ⌃Space selects the column,
/// ⇧Space the row, Delete clears.
extension GridBodyView {
    override func mouseDown(with event: NSEvent) {
        guard let grid,
            let point = grid.metrics.cell(
                at: convert(event.locationInWindow, from: nil))
        else { return }
        if event.clickCount >= 2 {
            grid.beginEdit(at: point)
            return
        }
        if event.modifierFlags.contains(.shift) {
            grid.extendSelection(to: point)
        } else {
            grid.selection = grid.selection.clicked(point)
        }
        // Drag extends the rectangle.
        var current = event
        while current.type != .leftMouseUp {
            guard
                let next = window?.nextEvent(
                    matching: [.leftMouseDragged, .leftMouseUp])
            else { return }
            current = next
            guard
                let p = grid.metrics.cell(
                    at: convert(current.locationInWindow, from: nil))
            else { continue }
            grid.extendSelection(to: p)
        }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard let grid,
            let point = grid.metrics.cell(
                at: convert(event.locationInWindow, from: nil))
        else { return nil }
        let rows = grid.selection.rowSet(limit: grid.dataSource?.rowCount ?? 0)
        let columns = grid.selection.columnSet(
            limit: grid.dataSource?.columnCount ?? 0)
        if !rows.contains(point.row) || !columns.contains(point.column) {
            grid.selection = grid.selection.clicked(point)
        }
        return grid.delegate?.grid(
            grid, menuFor: .cell(row: point.row, column: point.column))
    }

    override func rightMouseDown(with event: NSEvent) {
        if let menu = menu(for: event) {
            NSMenu.popUpContextMenu(menu, with: event, for: self)
        }
    }

    // swiftlint:disable:next cyclomatic_complexity
    override func keyDown(with event: NSEvent) {
        guard let grid, let source = grid.dataSource else { return }
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let shift = mods.contains(.shift)
        let command = mods.contains(.command)
        let control = mods.contains(.control)
        switch event.keyCode {
        case 123: moveOrJump(grid, dRow: 0, dColumn: -1, shift: shift, command: command)
        case 124: moveOrJump(grid, dRow: 0, dColumn: 1, shift: shift, command: command)
        case 125: moveOrJump(grid, dRow: 1, dColumn: 0, shift: shift, command: command)
        case 126: moveOrJump(grid, dRow: -1, dColumn: 0, shift: shift, command: command)
        case 48:  // Tab / ⇧Tab
            moveOrJump(grid, dRow: 0, dColumn: shift ? -1 : 1, shift: false, command: false)
        case 36, 76:  // Return / Enter edits in place
            if let cell = grid.selection.activeCell { grid.beginEdit(at: cell) }
        case 120:  // F2
            if let cell = grid.selection.activeCell { grid.beginEdit(at: cell) }
        case 51, 117:  // Delete / Forward Delete clears
            grid.delegate?.gridDeleteSelection(grid)
        case 49:  // Space: ⌃Space column, ⇧Space row
            if control, let cell = grid.selection.activeCell {
                grid.selectColumn(cell.column, shift: false, command: false)
            } else if shift, let cell = grid.selection.activeCell {
                grid.selectRow(cell.row, shift: false, command: false)
            }
        case 0 where command:  // ⌘A
            grid.selectAll()
        case 8 where command:  // ⌘C
            copySelection(grid)
        case 7 where command:  // ⌘X
            copySelection(grid)
            grid.delegate?.gridDeleteSelection(grid)
        case 9 where command && mods.contains(.option):  // ⌥⌘V
            pasteAtActiveCell(grid, transposed: true)
        case 9 where command:  // ⌘V
            pasteAtActiveCell(grid, transposed: false)
        default:
            // Typing replaces the cell content (UI §7).
            if let characters = event.characters,
                let first = characters.first, first.isASCII,
                !first.isWhitespace || first == " ",
                let cell = grid.selection.activeCell,
                cell.row < source.rowCount, cell.column < source.columnCount
            {
                grid.beginEdit(at: cell, text: String(first))
            } else {
                super.keyDown(with: event)
            }
        }
    }

    private func moveOrJump(
        _ grid: GridContainerView, dRow: Int, dColumn: Int,
        shift: Bool, command: Bool
    ) {
        guard let source = grid.dataSource else { return }
        if command {
            grid.selection = grid.selection.jumped(
                dRow: dRow, dColumn: dColumn,
                rows: source.rowCount, columns: source.columnCount
            ) { point in
                !(source.text(row: point.row, column: point.column).isEmpty)
            }
        } else {
            grid.selection = grid.selection.moved(
                dRow: dRow, dColumn: dColumn, extend: shift,
                rows: source.rowCount, columns: source.columnCount)
        }
        if let cell = grid.selection.activeCell { grid.scrollTo(cell) }
    }

    private func copySelection(_ grid: GridContainerView) {
        guard let source = grid.dataSource else { return }
        let text = GridClipboard.copy(
            grid.selection, rows: source.rowCount, columns: source.columnCount
        ) { r, c in
            source.text(row: r, column: c)
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private func pasteAtActiveCell(_ grid: GridContainerView, transposed: Bool) {
        guard let text = NSPasteboard.general.string(forType: .string),
            let cell = grid.selection.activeCell
        else { return }
        var rows = GridClipboard.parse(text)
        if transposed { rows = transpose(rows) }
        grid.delegate?.grid(grid, paste: rows, at: cell)
    }

    private func transpose(_ rows: [[String]]) -> [[String]] {
        let columns = rows.map { $0.count }.max() ?? 0
        return (0..<columns).map { c in rows.map { $0[safe: c] ?? "" } }
    }
}

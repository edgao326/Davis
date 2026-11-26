import AppKit
import Foundation

/// `--bench-grid` support: draws the visible part of a 1,000,000 × 20 grid
/// into an offscreen bitmap and returns the time per frame in milliseconds.
public enum GridBench {
    /// A fixed 1,000,000 × 20 data source.
    final class Stub: GridAdapter {
        var rowCount: Int { 1_000_000 }
        var columnCount: Int { 20 }

        func header(_ column: Int) -> GridColumnHeader {
            GridColumnHeader(name: "\(column + 1)", meta: "Y · Numeric", width: 96)
        }

        func text(row: Int, column: Int) -> String {
            CellFormatter.display(
                Double(row) + Double(column) / 10,
                format: .automatic(significant: 6))
        }

        func cellStyle(row: Int, column: Int) -> GridCellStyle { GridCellStyle() }
        func width(of column: Int) -> CGFloat { 96 }

        func grid(_ g: GridContainerView, commit text: String, row: Int, column: Int) -> Bool {
            true
        }
        func grid(_ g: GridContainerView, paste rows: [[String]], at origin: GridPoint) {}
        func gridDeleteSelection(_ g: GridContainerView) {}
        func gridSelectionChanged(_ g: GridContainerView) {}
        func grid(_ g: GridContainerView, resize column: Int, to width: CGFloat) {}
        func gridAddColumn(_ g: GridContainerView) {}
    }

    /// Milliseconds per frame drawing the visible rect of the stub (release).
    public static func run(frames: Int = 40) -> Double? {
        let adapter = Stub()
        let grid = GridContainerView(
            frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        grid.dataSource = adapter
        grid.frame = NSRect(x: 0, y: 0, width: 800, height: 600)
        grid.layoutSubtreeIfNeeded()
        let body = grid.scrollView.documentView as? GridBodyView
        guard let body else { return nil }
        let visible = NSRect(x: 0, y: 0, width: 800, height: 600)
        guard
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: Int(visible.width),
                pixelsHigh: Int(visible.height),
                bitsPerSample: 8, samplesPerPixel: 4,
                hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0, bitsPerPixel: 0)
        else { return nil }
        let start = Date()
        for _ in 0..<frames {
            NSGraphicsContext.saveGraphicsState()
            if let context = NSGraphicsContext(bitmapImageRep: rep) {
                NSGraphicsContext.current = context
                body.draw(visible)
            }
            NSGraphicsContext.restoreGraphicsState()
        }
        let elapsed = Date().timeIntervalSince(start)
        return elapsed / Double(frames) * 1000
    }
}

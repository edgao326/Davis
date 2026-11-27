import AppKit
import PDFKit

/// Shows the bundled operation manual in its own window. The PDF is read in-app with PDFKit
/// so it never goes through Preview, which quarantines files it opens from an unsigned app.
@MainActor
public final class OperationManualWindow: NSObject, NSWindowDelegate {
    public static let shared = OperationManualWindow()

    private var window: NSWindow?

    public func show() {
        if let window {
            window.makeKeyAndOrderFront(nil)
            return
        }
        guard let url = Resources.operationManualURL, let document = PDFDocument(url: url) else {
            NSSound.beep()
            return
        }
        let pdfView = PDFView()
        pdfView.document = document
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.backgroundColor = .windowBackgroundColor

        let window = NSWindow(
            contentRect: NSRect(
                x: 0, y: 0, width: DS.Size.handbookDefaultWidth, height: DS.Size.handbookDefaultHeight),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false)
        window.title = String(localized: "Davis Operation Manual")
        window.contentMinSize = NSSize(width: DS.Size.handbookWidth, height: DS.Size.handbookHeight)
        window.contentView = pdfView
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.setFrameAutosaveName("DavisOperationManual")
        self.window = window
        window.makeKeyAndOrderFront(nil)
    }

    public func windowWillClose(_ notification: Notification) {
        window = nil
    }
}

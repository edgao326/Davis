import SwiftUI

/// Captures the `NSWindow` a view lives in so commands can act on it.
struct WindowAccessor: NSViewRepresentable {
    weak var document: DavisDocument?

    final class Coordinator {
        weak var window: NSWindow?
        var observation: NSKeyValueObservation?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        NSView()
    }

    func updateNSView(_ view: NSView, context: Context) {
        let coordinator = context.coordinator
        DispatchQueue.main.async {
            guard let document, let window = view.window, coordinator.window !== window else { return }
            coordinator.window = window
            document.window = window
            let nativeDocument = window.windowController?.document as? NSDocument
            coordinator.observation = nativeDocument?.observe(\.fileModificationDate) { [weak document] _, _ in
                DispatchQueue.main.async { document?.acknowledgeSave() }
            }
        }
    }
}

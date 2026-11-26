import SwiftUI

/// Hosts `GridContainerView` in SwiftUI. `revision` bumps reload the grid.
public struct GridEditorView: NSViewRepresentable {
    public typealias NSViewType = GridContainerView

    let adapter: GridAdapter
    /// Bumped when the underlying data changes (e.g. project revision).
    var revision: Int = 0
    /// Called once with the live view so the host can keep a reference.
    var onReady: (GridContainerView) -> Void = { _ in }

    public init(
        adapter: GridAdapter, revision: Int = 0,
        onReady: @escaping (GridContainerView) -> Void = { _ in }
    ) {
        self.adapter = adapter
        self.revision = revision
        self.onReady = onReady
    }

    public func makeNSView(context: Context) -> GridContainerView {
        let view = GridContainerView()
        view.dataSource = adapter
        view.delegate = adapter
        view.reloadData()
        onReady(view)
        return view
    }

    public func updateNSView(_ view: GridContainerView, context: Context) {
        view.reloadData()
    }
}

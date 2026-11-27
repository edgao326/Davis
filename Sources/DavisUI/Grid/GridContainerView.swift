import AppKit
import Foundation

/// The custom spreadsheet grid (architecture §10): corner + header + gutter
/// over an `NSScrollView` whose document view draws only the visible cells.
/// Generic over `GridDataSource`/`GridDelegate` — table logic lives in the
/// adapter.
public final class GridContainerView: NSView {
    public weak var dataSource: GridDataSource? {
        didSet { reloadData() }
    }
    public weak var delegate: GridDelegate?

    let corner = GridCornerView()
    let header = GridHeaderView()
    let gutter = GridGutterView()
    let scrollView = NSScrollView()
    let body = GridBodyView()

    public private(set) var metrics = GridMetrics(rowHeight: DS.Size.gridRow)
    public var selection: GridSelection = .cells(
        anchor: GridPoint(row: 0, column: 0), active: GridPoint(row: 0, column: 0)
    )
    {
        didSet { selectionChanged() }
    }

    var gutterWidth: CGFloat { DS.Size.gridRowHeader }
    var headerHeight: CGFloat {
        if dataSource?.isCompactHeader == true { return DS.Size.gridHeaderCompact }
        return (dataSource?.showsComments ?? false)
            ? DS.Size.gridHeaderWithComment : DS.Size.gridHeader
    }

    /// The cell currently being edited in place, if any.
    public private(set) var editingCell: GridPoint?
    var onEditingChanged: (Bool) -> Void = { _ in }
    /// The single borderless editing field.
    let editField = NSTextField()

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        corner.grid = self
        header.grid = self
        gutter.grid = self
        body.grid = self
        scrollView.documentView = body
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        addSubview(scrollView)
        addSubview(header)
        addSubview(gutter)
        addSubview(corner)

        editField.isBordered = false
        editField.drawsBackground = false
        editField.font = DS.NSFonts.data
        editField.focusRingType = .none
        editField.delegate = self
        editField.isHidden = true
        editField.target = self
        editField.action = #selector(commitEdit)

        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self, selector: #selector(clipBoundsChanged),
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView)
    }

    required init?(coder: NSCoder) { nil }

    deinit { NotificationCenter.default.removeObserver(self) }

    /// Subview frames are laid out top-down (header at y = 0).
    public override var isFlipped: Bool { true }

    // MARK: - Layout

    public override func layout() {
        super.layout()
        let h = headerHeight
        let g = gutterWidth
        corner.frame = NSRect(x: 0, y: 0, width: g, height: h)
        header.frame = NSRect(
            x: g, y: 0, width: max(0, bounds.width - g), height: h)
        gutter.frame = NSRect(
            x: 0, y: h, width: g, height: max(0, bounds.height - h))
        scrollView.frame = NSRect(
            x: g, y: h, width: max(0, bounds.width - g),
            height: max(0, bounds.height - h))
    }

    @objc private func clipBoundsChanged(_ note: Notification) {
        let origin = scrollView.contentView.bounds.origin
        // The body view is flipped: document y already counts from the top.
        header.offsetX = origin.x
        gutter.offsetY = origin.y
    }

    // MARK: - Data

    /// Rebuilds metrics and the body size after data or column-width changes.
    public func reloadData() {
        guard let source = dataSource else {
            metrics.setColumns(widths: [])
            metrics.rowCount = 0
            body.frame = .zero
            return
        }
        metrics.setColumns(
            widths: (0..<source.columnCount).map { source.width(of: $0) })
        metrics.rowCount = source.rowCount
        body.frame = NSRect(origin: .zero, size: metrics.contentSize)
        needsLayout = true
        header.needsDisplay = true
        gutter.needsDisplay = true
        body.needsDisplay = true
    }

    // MARK: - Selection

    public func selectAll() {
        selection = .all
    }

    func selectColumn(_ column: Int, shift: Bool, command: Bool) {
        selection = selection.columnClicked(column, shift: shift, command: command)
    }

    func selectRow(_ row: Int, shift: Bool, command: Bool) {
        selection = selection.rowClicked(row, shift: shift, command: command)
    }

    /// Extend the selection as if the user had dragged/shift-clicked to a cell.
    public func extendSelection(to point: GridPoint) {
        guard let source = dataSource else { return }
        selection = selection.extended(
            to: point, rows: source.rowCount, columns: source.columnCount)
    }

    private func selectionChanged() {
        header.needsDisplay = true
        gutter.needsDisplay = true
        body.needsDisplay = true
        delegate?.gridSelectionChanged(self)
        NSAccessibility.post(element: body, notification: .valueChanged)
    }

    /// Scrolls `point` into view.
    public func scrollTo(_ point: GridPoint) {
        body.scrollToVisible(metrics.rect(row: point.row, column: point.column))
    }

    /// Moves the active cell by an offset (Return/Tab after a commit).
    func moveActive(dRow: Int, dColumn: Int, extend: Bool) {
        guard let source = dataSource else { return }
        selection = selection.moved(
            dRow: dRow, dColumn: dColumn, extend: extend,
            rows: source.rowCount, columns: source.columnCount)
        if let cell = selection.activeCell { scrollTo(cell) }
    }

    // MARK: - Editing

    /// Opens the borderless field over `point` (`text` replaces the cell
    /// content — typing a character starts a fresh entry).
    public func beginEdit(at point: GridPoint, text: String? = nil) {
        guard let source = dataSource,
            point.row >= 0, point.row < source.rowCount,
            point.column >= 0, point.column < source.columnCount,
            delegate?.grid(self, isEditable: point.column) ?? true
        else { return }
        endEdit(commit: true)
        editingCell = point
        selection = .cells(anchor: point, active: point)
        editField.stringValue = text ?? source.text(row: point.row, column: point.column)
        let rect = metrics.rect(row: point.row, column: point.column)
        editField.frame = rect.insetBy(dx: 2, dy: 2)
        editField.isHidden = false
        editField.alignment =
            source.cellStyle(row: point.row, column: point.column)
                .alignment == .trailing ? .right : .left
        body.addSubview(editField)
        window?.makeFirstResponder(editField)
        editField.currentEditor()?.selectAll(nil)
        onEditingChanged(true)
    }

    /// Commits or cancels the open editor.
    public func endEdit(commit: Bool) {
        guard editingCell != nil else { return }
        if commit {
            commitEdit()
        } else {
            cancelEdit()
        }
    }

    @objc private func commitEdit() {
        guard let point = editingCell else { return }
        let accepted =
            delegate?.grid(
                self, commit: editField.stringValue,
                row: point.row, column: point.column) ?? true
        if accepted {
            dismissEditor()
        } else {
            shakeEditor()
        }
    }

    private func cancelEdit() {
        dismissEditor()
    }

    func dismissEditor() {
        editingCell = nil
        body.needsDisplay = true
        editField.isHidden = true
        editField.removeFromSuperview()
        window?.makeFirstResponder(body)
        onEditingChanged(false)
    }

    /// One shake on rejection (UI §7: "the field shakes once").
    private func shakeEditor() {
        let animation = CABasicAnimation(keyPath: "position.x")
        animation.fromValue = editField.layer?.position.x ?? 0
        animation.toValue = (editField.layer?.position.x ?? 0) + 6
        animation.duration = 0.07
        animation.repeatCount = 2
        animation.autoreverses = true
        editField.wantsLayer = true
        editField.layer?.add(animation, forKey: "shake")
    }
}

// MARK: - NSTextFieldDelegate

extension GridContainerView: NSTextFieldDelegate {
    public func control(
        _ control: NSControl, textView: NSTextView,
        doCommandBy commandSelector: Selector
    ) -> Bool {
        guard editingCell != nil else { return false }
        switch commandSelector {
        case #selector(NSResponder.insertTab(_:)):
            return finishEditing(commit: true, dRow: 0, dColumn: 1)
        case #selector(NSResponder.insertBacktab(_:)):
            return finishEditing(commit: true, dRow: 0, dColumn: -1)
        case #selector(NSResponder.insertNewline(_:)):
            return finishEditing(commit: true, dRow: 1, dColumn: 0)
        case #selector(NSResponder.cancelOperation(_:)):
            cancelEdit()
            return true
        default:
            return false
        }
        func finishEditing(commit: Bool, dRow: Int, dColumn: Int) -> Bool {
            commitEdit()
            if editingCell == nil {
                moveActive(dRow: dRow, dColumn: dColumn, extend: false)
            }
            return true
        }
    }
}

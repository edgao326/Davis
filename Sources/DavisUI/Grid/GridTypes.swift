import AppKit
import Foundation

/// What one column header draws (architecture §10): name, the role·type meta
/// line, the 2 pt role bar and the `ƒ` mark of generated columns.
public struct GridColumnHeader: Equatable {
    public var name: String
    public var meta: String
    public var comment: String = ""
    public var unit: String
    public var longName: String
    public var role: ColumnRoleKind
    public var isDerived = false
    public var width: CGFloat

    public init(
        name: String, meta: String, comment: String = "", unit: String = "", longName: String = "",
        role: ColumnRoleKind = .none, isDerived: Bool = false,
        width: CGFloat = 96
    ) {
        self.name = name
        self.meta = meta
        self.comment = comment
        self.unit = unit
        self.longName = longName
        self.role = role
        self.isDerived = isDerived
        self.width = width
    }
}

/// The role groups the header bar is tinted by (mirrors `ColumnRole` so the
/// grid stays free of table logic).
public enum ColumnRoleKind: String, Equatable {
    case x, y, z, xError, yError, label, none
}

/// How one cell is drawn.
public struct GridCellStyle: Equatable {
    public enum Alignment: Equatable {
        case leading, trailing
    }

    public var alignment: Alignment = .trailing
    public var masked = false
    /// Generated (formula/analysis) cells: read-only, `gridReadOnlyFill`.
    public var readOnly = false

    public init(
        alignment: Alignment = .trailing, masked: Bool = false,
        readOnly: Bool = false
    ) {
        self.alignment = alignment
        self.masked = masked
        self.readOnly = readOnly
    }
}

/// Where a context menu was opened.
public enum GridMenuTarget: Equatable {
    case header(column: Int)
    case cell(row: Int, column: Int)
    case addColumn
    case gutter(row: Int)
    case corner
}

/// The data the grid draws (architecture §10). No table-specific logic: the
/// adapter decides names, metas, styles and text.
public protocol GridDataSource: AnyObject {
    var rowCount: Int { get }
    var columnCount: Int { get }
    /// Header info for `column` (`columnCount` itself is the `＋` cell).
    func header(_ column: Int) -> GridColumnHeader
    /// Whether supplementary column information is visible.
    var showsComments: Bool { get }
    /// Whether the grid uses a one-line compact header without role bars (matrices).
    var isCompactHeader: Bool { get }
    /// Whether the trailing `＋` add-column cell is shown.
    var allowsAddColumn: Bool { get }
    func text(row: Int, column: Int) -> String
    func cellStyle(row: Int, column: Int) -> GridCellStyle
    /// Column width in points (user-resizable).
    func width(of column: Int) -> CGFloat
}

extension GridDataSource {
    public var showsComments: Bool { false }
    public var isCompactHeader: Bool { false }
    public var allowsAddColumn: Bool { true }
}

/// What the grid reports back (architecture §10).
public protocol GridDelegate: AnyObject {
    /// Commits the edited text; false rejects it (editor stays open).
    func grid(_ g: GridContainerView, commit text: String, row: Int, column: Int) -> Bool
    func grid(_ g: GridContainerView, paste rows: [[String]], at origin: GridPoint)
    func grid(_ g: GridContainerView, paste text: String, at origin: GridPoint, transposed: Bool)
    func gridDeleteSelection(_ g: GridContainerView)
    func gridSelectionChanged(_ g: GridContainerView)
    func grid(_ g: GridContainerView, menuFor target: GridMenuTarget) -> NSMenu?
    func grid(_ g: GridContainerView, resize column: Int, to width: CGFloat)
    func gridAddColumn(_ g: GridContainerView)
    /// True when `column` accepts typed input (false = generated column).
    func grid(_ g: GridContainerView, isEditable column: Int) -> Bool
}

extension GridDelegate {
    public func grid(_ g: GridContainerView, paste text: String, at origin: GridPoint, transposed: Bool) {
        let rows = GridClipboard.parse(text)
        grid(g, paste: transposed ? GridClipboard.transpose(rows) : rows, at: origin)
    }

    public func grid(_ g: GridContainerView, isEditable column: Int) -> Bool { true }
    public func grid(_ g: GridContainerView, menuFor target: GridMenuTarget) -> NSMenu? { nil }
}

/// One object backing a grid, used by the SwiftUI host and the adapters.
public protocol GridAdapter: GridDataSource, GridDelegate {}

/// A (row, column) cell address.
public struct GridPoint: Equatable, Hashable {
    public var row: Int
    public var column: Int

    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }
}

extension Array {
    /// Bounds-checked subscript shared by the grid and its adapters.
    public subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

import DavisCore
import Foundation

/// What the focused table editor lets commands do (installed on
/// `WorkspaceModel.tableActions` while a table editor has focus). Commands
/// never hold a view: they call these closures or read `tableSelection`.
public struct TableActions {
    /// Cut (true) or copy (false) the selection to the pasteboard.
    public var copy: (Bool) -> Void = { _ in }
    /// Paste pasteboard text at the active cell; `transposed` flips rows/cols.
    public var paste: (Bool) -> Void = { _ in }
    /// Select every cell.
    public var selectAll: () -> Void = {}
    /// Open the Go to Cell sheet.
    public var goToCell: () -> Void = {}
    /// Scroll `point` into view and make it the active cell.
    public var scrollTo: (GridPoint) -> Void = { _ in }
    /// Focus the formula editor on `column` (index into the table).
    public var editFormula: (Int) -> Void = { _ in }
    /// Begin in-place editing of the active cell.
    public var beginEdit: () -> Void = {}

    public init() {}
}

/// Which sheet a command wants the focused table editor to present.
public enum TableSheet: Equatable, Hashable {
    case sort
    case dimensions
    case goToCell
    case prepare(TablePreparationSelection)
}

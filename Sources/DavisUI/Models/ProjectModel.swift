import DavisCore
import Foundation

/// The observable face of one open project. Views never touch `ProjectState`
/// directly: every mutation goes through `perform`, which also registers one
/// undo step with the window's `UndoManager` (architecture §5).
@Observable
public final class ProjectModel {
    public let session: ProjectSession
    public private(set) var revision = 0

    /// The window's UndoManager; set by `ProjectWindow` from the environment.
    public var undoManager: UndoManager? {
        didSet { session.undoLimit = undoLimit }
    }

    public var undoLimit = 100 {
        didSet { session.undoLimit = undoLimit }
    }

    public init(state: ProjectState = ProjectState()) {
        session = ProjectSession(state: state)
        session.onChange = { [weak self] _ in
            self?.revision = self?.session.revision ?? 0
        }
    }

    public var state: ProjectState { session.state }

    @discardableResult
    public func perform(
        _ actionName: String, coalesce key: String? = nil,
        _ change: (inout ProjectState) throws -> Void
    )
        -> Result<Void, EditError>
    {
        let result = session.perform(actionName, coalesce: key, change)
        if case .success = result {
            registerUndo(name: actionName)
        }
        return result
    }

    // MARK: - UndoManager bridge

    private func registerUndo(name: String) {
        guard let manager = undoManager else { return }
        manager.registerUndo(withTarget: self) { model in model.undoLast(name) }
        manager.setActionName(name)
    }

    /// Runs while the UndoManager is undoing: registrations land on its redo
    /// stack automatically.
    private func undoLast(_ name: String) {
        session.undo()
        revision = session.revision
        undoManager?.registerUndo(withTarget: self) { model in model.redoLast(name) }
        undoManager?.setActionName(name)
    }

    private func redoLast(_ name: String) {
        session.redo()
        revision = session.revision
        undoManager?.registerUndo(withTarget: self) { model in model.undoLast(name) }
        undoManager?.setActionName(name)
    }

    public var canUndo: Bool { session.canUndo }
    public var canRedo: Bool { session.canRedo }
    public func undo() { undoManager?.undo() }
    public func redo() { undoManager?.redo() }
}

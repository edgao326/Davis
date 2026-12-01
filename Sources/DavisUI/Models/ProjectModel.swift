import DavisCore
import Foundation

/// The observable face of one open project. Views never touch `ProjectState`
/// directly: every mutation goes through `perform`, which also registers one
/// undo step with the window's `UndoManager` (architecture §5).
@Observable
public final class ProjectModel {
    public let session: ProjectSession
    public private(set) var revision = 0
    private var savedState: ProjectState
    var onChange: (() -> Void)?

    /// The window's UndoManager; set by `ProjectWindow` from the environment.
    public var undoManager: UndoManager? {
        didSet { session.undoLimit = undoLimit }
    }

    public var undoLimit = 100 {
        didSet { session.undoLimit = undoLimit }
    }

    public init(state: ProjectState = ProjectState()) {
        session = ProjectSession(state: state)
        savedState = state
        session.onChange = { [weak self] _ in
            guard let self else { return }
            self.revision = self.session.revision
            self.onChange?()
        }
    }

    public var state: ProjectState { session.state }

    func markSaved(_ state: ProjectState) {
        savedState = state
    }

    func hasUnsavedChanges(in node: NodeRef) -> Bool {
        _ = revision
        switch node {
        case .table(let id): return state.tables[id] != savedState.tables[id]
        case .matrix(let id): return state.matrices[id] != savedState.matrices[id]
        case .figure(let id): return state.figures[id] != savedState.figures[id]
        case .note(let id): return state.notes[id] != savedState.notes[id]
        case .notebook: return state.notebook != savedState.notebook
        case .folder: return false
        }
    }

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
    public func undo() {
        if let undoManager { undoManager.undo() } else { session.undo() }
    }

    public func redo() {
        if let undoManager { undoManager.redo() } else { session.redo() }
    }
}

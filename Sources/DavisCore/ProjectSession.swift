import Foundation

/// Main-thread-only editing session: validates each change, brings live analyses
/// up to date, and keeps snapshot undo. See architecture §5.
public final class ProjectSession {
    public private(set) var state: ProjectState
    public private(set) var revision = 0
    public var onChange: ((_ actionName: String) -> Void)?
    public var undoLimit = 100
    /// Injectable clock so tests control coalescing without sleeping.
    public var now: () -> Date = { Date() }

    private struct UndoStep {
        var action: String
        var key: String?
        var date: Date
        var before: ProjectState
    }

    private var undoStack: [UndoStep] = []
    private var redoStack: [(action: String, after: ProjectState)] = []

    public init(state: ProjectState = ProjectState()) {
        self.state = state
        self.undoLimit = CoreDefaults.current.undoLevels
    }

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    /// Runs `change` on a copy. If it throws, nothing changes. Otherwise live
    /// analyses are brought up to date (§6), the old state goes on the undo
    /// stack and `onChange` fires.
    @discardableResult
    public func perform(
        _ actionName: String, coalesce key: String? = nil,
        _ change: (inout ProjectState) throws -> Void
    ) -> Result<Void, EditError> {
        var next = state
        do {
            try change(&next)
        } catch let error as EditError {
            return .failure(error)
        } catch {
            return .failure(EditError(error.localizedDescription))
        }
        DerivationEngine.update(&next)
        let timestamp = now()
        if let key,
            let last = undoStack.last,
            last.key == key,
            timestamp.timeIntervalSince(last.date) < 1
        {
            undoStack[undoStack.count - 1].date = timestamp
        } else {
            undoStack.append(UndoStep(action: actionName, key: key, date: timestamp, before: state))
            if undoStack.count > undoLimit { undoStack.removeFirst(undoStack.count - undoLimit) }
        }
        redoStack.removeAll()
        state = next
        revision += 1
        onChange?(actionName)
        return .success(())
    }

    public func undo() {
        guard let step = undoStack.popLast() else { return }
        redoStack.append((step.action, state))
        state = step.before
        revision += 1
        onChange?("Undo \(step.action)")
    }

    public func redo() {
        guard let (action, after) = redoStack.popLast() else { return }
        undoStack.append(UndoStep(action: action, key: nil, date: now(), before: state))
        state = after
        revision += 1
        onChange?("Redo \(action)")
    }
}

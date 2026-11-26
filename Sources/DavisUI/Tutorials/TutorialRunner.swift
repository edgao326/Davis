import DavisCore
import Foundation

/// Tracks the active tutorial inside a project window: current step, check
/// evaluation, auto-advance, and completion persistence.
@Observable
public final class TutorialRunner {
    public let tutorial: Tutorial
    public var stepIndex: Int = 0
    public var showDetails: Bool = false
    public var isComplete: Bool = false
    public var events = SessionEvents()
    private let progress: TutorialProgress

    public init(tutorial: Tutorial, progress: TutorialProgress = .shared) {
        self.tutorial = tutorial
        self.progress = progress
    }

    public var currentStep: TutorialStep? {
        guard stepIndex >= 0 && stepIndex < tutorial.steps.count else { return nil }
        return tutorial.steps[stepIndex]
    }

    public var stepCount: Int { tutorial.steps.count }

    public func evaluate(state: ProjectState, workspace: WorkspaceState) {
        guard !isComplete, let step = currentStep else { return }
        if step.check.kind != "manual",
            TutorialChecker.evaluate(step.check, state: state, workspace: workspace, events: events)
        {
            advance()
        }
    }

    public func next() {
        advance()
    }

    public func previous() {
        if isComplete {
            isComplete = false
            stepIndex = max(0, tutorial.steps.count - 1)
        } else if stepIndex > 0 {
            stepIndex -= 1
        }
    }

    @discardableResult
    public func doItForMe(project: ProjectModel, workspace: WorkspaceModel) -> Bool {
        guard let step = currentStep, let action = step.perform else { return false }
        let ok = TutorialActions.perform(
            action,
            stepTitle: "\(tutorial.title) · Step \(step.id)",
            project: project,
            workspace: workspace,
            events: &events)
        evaluate(state: project.state, workspace: workspace.workspaceState())
        return ok
    }

    private func advance() {
        if stepIndex + 1 < tutorial.steps.count {
            stepIndex += 1
        } else {
            isComplete = true
            progress.markCompleted(tutorial.id)
        }
    }
}

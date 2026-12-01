import DavisCore
import Foundation
import Testing

@testable import DavisUI

@Suite("TutorialTests")
struct TutorialTests {
    @Test func allTutorialsDecodeAndUseKnownChecksAndActions() {
        #expect(TutorialCatalog.all.count == 7)
        for tutorial in TutorialCatalog.all {
            #expect(!tutorial.steps.isEmpty, Comment(rawValue: tutorial.id))
            for step in tutorial.steps {
                #expect(
                    TutorialChecker.knownKinds.contains(step.check.kind),
                    Comment(rawValue: "\(tutorial.id) step \(step.id): \(step.check.kind)"))
                if let action = step.perform {
                    #expect(
                        TutorialActions.knownActions.contains(action),
                        Comment(rawValue: "\(tutorial.id) step \(step.id): \(action)"))
                }
            }
        }
    }

    @Test func everyTutorialReplaysToCompletionViaPerform() {
        let suiteName = "davis.test.tutorialReplay.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        for tutorial in TutorialCatalog.all {
            let doc = DavisDocument(request: .tutorial(tutorial.id))
            let progress = TutorialProgress(defaults: defaults)
            let runner = TutorialRunner(tutorial: tutorial, progress: progress)

            for step in tutorial.steps {
                guard !runner.isComplete else { break }
                if step.check.kind == "manual" {
                    runner.next()
                    continue
                }
                guard step.perform != nil else {
                    Issue.record("Non-manual step without perform: \(tutorial.id) step \(step.id)")
                    continue
                }
                let beforeIdx = runner.stepIndex
                let ok = runner.doItForMe(project: doc.project, workspace: doc.workspace)
                #expect(ok, Comment(rawValue: "\(tutorial.id) step \(step.id) perform failed"))
                #expect(
                    runner.isComplete || runner.stepIndex > beforeIdx,
                    Comment(rawValue: "\(tutorial.id) step \(step.id) check did not pass"))
            }
            #expect(runner.isComplete, Comment(rawValue: "\(tutorial.id) did not finish"))
            #expect(progress.isCompleted(tutorial.id), Comment(rawValue: "\(tutorial.id) not marked complete"))
        }
    }

    @Test func everyCheckKindHasNegativeCaseOnEmptyState() {
        let empty = ProjectState()
        let ws = WorkspaceState()
        let noEvents = SessionEvents()

        let specs: [TutorialCheckSpec] = [
            TutorialCheckSpec(kind: "manual"),
            TutorialCheckSpec(kind: "itemExists", arg: "table"),
            TutorialCheckSpec(kind: "tableHasNumbers", count: 7, columns: 2),
            TutorialCheckSpec(kind: "figureHasSeries", arg: "scatter"),
            TutorialCheckSpec(kind: "axisTitlesSet"),
            TutorialCheckSpec(kind: "figureTitleSet"),
            TutorialCheckSpec(kind: "figureExported"),
            TutorialCheckSpec(kind: "tableImported"),
            TutorialCheckSpec(kind: "functionSeriesExists"),
            TutorialCheckSpec(kind: "tableHasRows", count: 300),
            TutorialCheckSpec(kind: "columnHasFormula"),
            TutorialCheckSpec(kind: "formulaColumns", count: 2),
            TutorialCheckSpec(kind: "seriesHasErrorBars"),
            TutorialCheckSpec(kind: "analysisExists", arg: "fit"),
            TutorialCheckSpec(kind: "fitUsesWeighting"),
            TutorialCheckSpec(kind: "figureSizeIs", arg: "singleColumn"),
            TutorialCheckSpec(kind: "columnHasRole", arg: "yError"),
        ]
        #expect(Set(specs.map(\.kind)) == TutorialChecker.knownKinds)
        for spec in specs {
            #expect(
                !TutorialChecker.evaluate(spec, state: empty, workspace: ws, events: noEvents),
                Comment(rawValue: "Expected false on empty state for \(spec.kind)"))
        }
    }
}

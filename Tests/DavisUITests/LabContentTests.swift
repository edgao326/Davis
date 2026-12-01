import DavisCore
import DavisIO
import Foundation
import Testing

@testable import DavisUI

@Suite("LabContentTests")
struct LabContentTests {
    @Test func labDataFilesResolveAndImportWithTheirMissingCounts() throws {
        let expected: [String: (columns: Int, rows: Int, missing: Int)] = [
            "cooling-lab.csv": (3, 21, 1),
            "cup-trials.csv": (2, 16, 1),
            "pilot-spring.csv": (3, 10, 0),
            "pilot-reaction.csv": (2, 20, 1),
        ]
        #expect(Set(expected.keys) == Set(SampleBuilder.labDataFiles))
        for (name, shape) in expected {
            let url = try #require(SampleCatalog.sampleDataURL(named: name), Comment(rawValue: name))
            let raw = try Data(contentsOf: url)
            let imported = try TextImporter.read(raw, options: TextImporter.detect(raw))
            #expect(imported.columns.count == shape.columns, Comment(rawValue: name))
            #expect(imported.rowCount == shape.rows, Comment(rawValue: name))
            let missing = imported.columns.reduce(0) { total, column in
                guard case .number(let values) = column.column.values else { return total }
                return total + values.filter(\.isNaN).count
            }
            #expect(missing == shape.missing, Comment(rawValue: name))
            for column in imported.columns {
                if case .number = column.column.values {
                    #expect(column.column.name.contains("("), Comment(rawValue: "\(name): unit in \(column.column.name)"))
                }
            }
        }
    }

    @Test func everyStudyQuestionHasATeachingTopic() {
        for question in StudyQuestion.allCases {
            let target = HelpTopics.resolve("study.\(question.rawValue)")
            #expect(target != nil, Comment(rawValue: question.rawValue))
            if let target, let anchor = target.anchor {
                let page = HandbookIndex.shared.page(id: target.pageID)
                #expect(page?.headings.contains { $0.anchor == anchor } == true, Comment(rawValue: anchor))
            }
        }
    }

    @Test func labTutorialStartsEmptyAndEndsInAReport() throws {
        let tutorial = try #require(TutorialCatalog.all.first { $0.id == "lab-report" })
        #expect(tutorial.startSample == nil)
        #expect(tutorial.steps.allSatisfy { $0.detail.hasPrefix("Why?") })
        #expect(tutorial.steps.contains { $0.check.kind == "columnHasRole" })
        #expect(tutorial.steps.first { $0.id == 3 }?.instruction.contains("The n column shows 20 values") == true)
        #expect(tutorial.steps.first { $0.id == 5 }?.check.kind == "manual")
        #expect(tutorial.steps.first { $0.id == 7 }?.instruction.contains("Select the fitted Temperature vs time plot") == true)
        #expect(tutorial.steps.first { $0.id == 8 }?.instruction.contains("Add Prose ▸ Interpretation") == true)
        #expect(tutorial.steps.last?.instruction.contains("Control-click the fit result") == true)
        #expect(tutorial.steps.last?.detail.contains("weighted Linear fit") == true)
        #expect(TutorialSummaries.all.contains { $0.id == tutorial.id && $0.minutes == tutorial.minutes })
        #expect(SampleCatalog.entry(id: "cooling-lab") != nil)
    }

    @Test func actionLinksSitOnTheirOwnLineSoProseStaysReadable() throws {
        let link = try Regex(#"\[[^\]]+\]\(davis://[^)]+\)"#)
        for doc in HandbookIndex().orderedPages where doc.id.hasPrefix("learn-") {
            for line in doc.rawMarkdown.split(separator: "\n") where line.contains("davis://") {
                let rest = String(line).replacing(link, with: "")
                let onlyLinks = rest.allSatisfy(\.isWhitespace)
                #expect(onlyLinks, "Inline action link on \(doc.id): \(line)")
            }
        }
    }

    @Test func labTutorialFitIsYErrorWeightedAndDrawnOnTheFigure() throws {
        let suiteName = "davis.test.labReplay.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tutorial = try #require(TutorialCatalog.all.first { $0.id == "lab-report" })
        let doc = DavisDocument(request: .tutorial(tutorial.id))
        let runner = TutorialRunner(tutorial: tutorial, progress: TutorialProgress(defaults: defaults))
        for _ in tutorial.steps where !runner.isComplete {
            if runner.currentStep?.check.kind == "manual" {
                runner.next()
            } else {
                #expect(runner.doItForMe(project: doc.project, workspace: doc.workspace))
            }
        }
        let state = doc.project.state
        let fits = state.derivations.values.compactMap { deriv -> FitSpec? in
            if case .fit(let spec) = deriv.spec { return spec }
            return nil
        }
        #expect(fits.map(\.weighting) == [.yError])
        let figure = try #require(state.figures.values.first)
        #expect(figure.layers[0].series.contains { $0.kind == .line })
        #expect(figure.layers[0].bottom.title == "Time (s)")
        #expect(figure.layers[0].left.title == "Temperature (°C)")
    }
}

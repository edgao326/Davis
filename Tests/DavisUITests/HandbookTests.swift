import DavisCore
import DavisUI
import Foundation
import Testing

@Suite("HandbookTests")
struct HandbookTests {
    @Test func helpMarkParsesEveryElement() {
        let md = """
        ---
        title: Sample Page
        summary: One short line.
        keywords: alpha, beta
        ---

        # Heading One

        ## Section Two

        ### Sub Heading

        A paragraph with **bold**, *italic*, `code`, [page](start-welcome), and [Run](davis://sample/first-plot).

        - First item
        - Second item

        1. Step one
        2. Step two

        ```
        sin(x)/x
        ```

        ![Preview](example.png)

        | Col A | Col B |
        |---|---|
        | 1 | 2 |

        > **Tip** Press ⌘K to search.
        """
        let doc = HelpMark.parse(id: "sample", markdown: md)
        #expect(doc.title == "Sample Page")
        #expect(doc.summary == "One short line.")
        #expect(doc.keywords == ["alpha", "beta"])
        #expect(doc.headings.count == 3)
        #expect(doc.headings[1].anchor == "section-two")
        #expect(doc.blocks.contains { if case .bulletList = $0 { return true }; return false })
        #expect(doc.blocks.contains { if case .numberedList = $0 { return true }; return false })
        #expect(doc.blocks.contains { if case .codeBlock("sin(x)/x") = $0 { return true }; return false })
        #expect(doc.blocks.contains { if case .image(alt: "Preview", name: "example.png") = $0 { return true }; return false })
        #expect(doc.blocks.contains { if case .table = $0 { return true }; return false })
        #expect(doc.blocks.contains { if case .callout(kind: "Tip", _) = $0 { return true }; return false })
    }

    @Test func everyPageHasMetadataNoForbiddenWordingAndValidLinks() {
        let index = HandbookIndex()
        let expectedIDs = index.sections.flatMap(\.pageIDs)
        #expect(index.orderedPages.count == expectedIDs.count)

        let sampleIDs = Set(SampleCatalog.all.map(\.id))
        let tutorialIDs = Set(TutorialCatalog.all.map(\.id))
        let commandIDs = Set(CommandRegistry.standard.commands.map(\.id))

        for doc in index.orderedPages {
            #expect(!doc.title.isEmpty, "Missing title on \(doc.id)")
            #expect(!doc.summary.isEmpty, "Missing summary on \(doc.id)")
            #expect(!doc.rawMarkdown.contains("Please"), "Found 'Please' on \(doc.id)")
            // No exclamation marks at sentence end (outside code blocks / markdown image syntax ![])
            for block in doc.blocks {
                switch block {
                case .paragraph(let inlines), .callout(_, let inlines):
                    checkInlines(
                        inlines, in: doc, index: index,
                        sampleIDs: sampleIDs, tutorialIDs: tutorialIDs, commandIDs: commandIDs)
                case .bulletList(let items), .numberedList(let items):
                    for item in items {
                        checkInlines(
                            item, in: doc, index: index,
                            sampleIDs: sampleIDs, tutorialIDs: tutorialIDs, commandIDs: commandIDs)
                    }
                case .table(let headers, let rows):
                    for cell in headers {
                        checkInlines(
                            cell, in: doc, index: index,
                            sampleIDs: sampleIDs, tutorialIDs: tutorialIDs, commandIDs: commandIDs)
                    }
                    for row in rows {
                        for cell in row {
                            checkInlines(
                                cell, in: doc, index: index,
                                sampleIDs: sampleIDs, tutorialIDs: tutorialIDs, commandIDs: commandIDs)
                        }
                    }
                default:
                    break
                }
            }
        }
    }

    @Test func everyHelpTopicResolvesToExistingPage() {
        let index = HandbookIndex()
        for (topic, target) in HelpTopics.mapping {
            let page = index.page(id: target.pageID)
            #expect(page != nil, "HelpTopic \(topic) -> missing page \(target.pageID)")
            if let anchor = target.anchor, let page {
                #expect(
                    page.headings.contains { $0.anchor == anchor },
                    "HelpTopic \(topic) -> missing anchor \(anchor) in \(target.pageID)")
            }
        }
    }

    @Test func searchRanksExpectedPages() {
        let index = HandbookIndex()
        let gaussHits = index.search("gauss")
        #expect(!gaussHits.isEmpty)
        let topThree = gaussHits.prefix(3).map(\.page.id)
        #expect(topThree.contains("analysis-fit-builtin"))

        let csvHits = index.search("csv")
        #expect(csvHits.contains { $0.page.id == "tables-importing" })
    }

    @Test func operationManualIsBundledAsPDF() throws {
        let url = try #require(Resources.operationManualURL)
        let data = try Data(contentsOf: url)
        #expect(data.starts(with: Data("%PDF".utf8)))
        #expect(data.count > 100_000)
    }

    @Test func generatedReferencePagesMatchLiveCode() {
        let index = HandbookIndex()
        for generated in HandbookGenerator.generatedPages() {
            let pageID = (generated.filename as NSString).deletingPathExtension
            let bundled = index.page(id: pageID)
            #expect(bundled != nil, "Missing bundled generated page \(pageID)")
            #expect(bundled?.rawMarkdown == generated.content, "Stale generated page \(pageID)")
        }
    }

    private func checkInlines(
        _ inlines: [HelpInline], in doc: HelpDocument, index: HandbookIndex,
        sampleIDs: Set<String>, tutorialIDs: Set<String>, commandIDs: Set<String>
    ) {
        for item in inlines {
            switch item {
            case .text(let s), .bold(let s), .italic(let s):
                #expect(!s.contains("!"), "Exclamation mark in \(doc.id): \(s)")
            case .link(_, let target):
                switch target {
                case .page(let targetID, let anchor):
                    let dest = index.page(id: targetID)
                    #expect(dest != nil, "Broken page link \(targetID) in \(doc.id)")
                    if let anchor, let dest {
                        #expect(
                            dest.headings.contains { $0.anchor == anchor },
                            "Broken anchor \(targetID)#\(anchor) in \(doc.id)")
                    }
                case .sample(let sid):
                    #expect(sampleIDs.contains(sid), "Broken sample link \(sid) in \(doc.id)")
                case .tutorial(let tid):
                    #expect(tutorialIDs.contains(tid), "Broken tutorial link \(tid) in \(doc.id)")
                case .command(let cid):
                    #expect(commandIDs.contains(cid), "Broken command link \(cid) in \(doc.id)")
                case .external:
                    break
                }
            case .code:
                break
            }
        }
    }
}

import Foundation

public struct HandbookSection: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let pageIDs: [String]
}

public struct HandbookSearchHit: Identifiable, Equatable {
    public let page: HelpDocument
    public let score: Int
    public var id: String { page.id }
}

/// Loads all bundled Handbook pages, organizes them into sections (§6.2),
/// and provides ranked search (title > heading > keywords > body).
public final class HandbookIndex {
    public static let shared = HandbookIndex()

    public let sections: [HandbookSection] = [
        HandbookSection(
            id: "start", title: "Start",
            pageIDs: ["start-welcome", "start-window", "start-projects"]),
        HandbookSection(
            id: "learn", title: "Learn",
            pageIDs: [
                "learn-lab", "learn-choosing", "learn-uncertainty", "learn-missing-data",
                "learn-fit-checks", "learn-relationships", "learn-reporting",
            ]),
        HandbookSection(
            id: "tables", title: "Tables",
            pageIDs: [
                "tables-entering", "tables-importing", "tables-columns",
                "tables-formulas", "tables-transform", "tables-statistics",
            ]),
        HandbookSection(
            id: "figures", title: "Figures",
            pageIDs: [
                "figures-making", "figures-types", "figures-function",
                "figures-axes", "figures-styling", "figures-layers",
                "figures-annotations", "figures-themes", "figures-export",
            ]),
        HandbookSection(
            id: "matrices", title: "Matrices",
            pageIDs: ["matrices-working", "matrices-plots"]),
        HandbookSection(
            id: "analysis", title: "Analysis",
            pageIDs: [
                "analysis-overview", "analysis-fit-builtin", "analysis-fit-custom",
                "analysis-multipeak", "analysis-fft", "analysis-fft-filter",
                "analysis-smoothing", "analysis-interpolation",
                "analysis-calculus", "analysis-correlation",
            ]),
        HandbookSection(
            id: "formulas", title: "Formulas",
            pageIDs: ["formulas-writing", "reference-functions"]),
        HandbookSection(
            id: "python", title: "Python",
            pageIDs: ["python-setup", "python-module", "python-examples"]),
        HandbookSection(
            id: "reference", title: "Reference",
            pageIDs: [
                "reference-menus", "reference-shortcuts", "reference-fit-models",
                "reference-import", "reference-file-format", "reference-settings",
            ]),
        HandbookSection(
            id: "more", title: "More",
            pageIDs: ["more-qa", "more-troubleshooting", "more-from-scidavis"]),
    ]

    public let pages: [String: HelpDocument]
    public let orderedPages: [HelpDocument]

    public init() {
        var map: [String: HelpDocument] = [:]
        var ordered: [HelpDocument] = []
        for section in sections {
            for pid in section.pageIDs {
                if let doc = Self.loadPage(id: pid) {
                    map[pid] = doc
                    ordered.append(doc)
                }
            }
        }
        self.pages = map
        self.orderedPages = ordered
    }

    public func page(id: String) -> HelpDocument? {
        pages[id]
    }

    public func previousPage(before id: String) -> HelpDocument? {
        guard let idx = orderedPages.firstIndex(where: { $0.id == id }), idx > 0 else { return nil }
        return orderedPages[idx - 1]
    }

    public func nextPage(after id: String) -> HelpDocument? {
        guard let idx = orderedPages.firstIndex(where: { $0.id == id }),
            idx + 1 < orderedPages.count
        else { return nil }
        return orderedPages[idx + 1]
    }

    /// Ranked search: title > heading > keywords > summary/body.
    public func search(_ query: String) -> [HandbookSearchHit] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        let terms = q.split(separator: " ").map(String.init)

        var hits: [HandbookSearchHit] = []
        for doc in orderedPages {
            var score = 0
            let titleL = doc.title.lowercased()
            let summaryL = doc.summary.lowercased()
            let bodyL = doc.plainText.lowercased()
            let headingsL = doc.headings.map { $0.text.lowercased() }
            let keywordsL = doc.keywords.map { $0.lowercased() }

            var allMatched = true
            for term in terms {
                var termScore = 0
                if titleL.contains(term) { termScore += 100 }
                if headingsL.contains(where: { $0.contains(term) }) { termScore += 40 }
                if keywordsL.contains(where: { $0.contains(term) }) { termScore += 30 }
                if summaryL.contains(term) { termScore += 15 }
                if bodyL.contains(term) { termScore += 5 }
                if termScore == 0 {
                    allMatched = false
                    break
                }
                score += termScore
            }
            if allMatched && score > 0 {
                hits.append(HandbookSearchHit(page: doc, score: score))
            }
        }
        return hits.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            return $0.page.title < $1.page.title
        }
    }

    private static func loadPage(id: String) -> HelpDocument? {
        let subdirs = [
            "Handbook", "Handbook/reference",
            "Resources/Handbook", "Resources/Handbook/reference",
        ]
        for sub in subdirs {
            if let url = Resources.bundle.url(forResource: id, withExtension: "md", subdirectory: sub),
                let text = try? String(contentsOf: url, encoding: .utf8)
            {
                return HelpMark.parse(id: id, markdown: text)
            }
        }
        return nil
    }
}

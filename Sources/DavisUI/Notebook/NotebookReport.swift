import DavisCore
import DavisIO
import DavisPlot
import Foundation

enum NotebookReport {
    static func packet(from original: ProjectState) throws -> NotebookExportPacket {
        var state = original
        DerivationEngine.update(&state)
        guard let notebook = state.notebook, !notebook.blocks.isEmpty else {
            throw EditError("Add at least one block before exporting the Notebook.")
        }
        let title = notebook.title.trimmingCharacters(in: .whitespacesAndNewlines)
        var sections = ["# \(escaped(title.isEmpty ? "Notebook" : title))"]
        var assets: [String: Data] = [:]
        var issues: [String] = []
        for (index, block) in notebook.blocks.enumerated() {
            if case .prose(let text) = block.content {
                sections.append("## \(escaped(block.title))\n\n\(text)")
                continue
            }
            do {
                let title: String
                let status: NotebookLinkStatus
                let snapshot: NotebookBlock.Snapshot
                switch block.content {
                case .prose: continue
                case .frozen(_, let value):
                    (title, status, snapshot) = (block.title, .frozen, value)
                case .linked(let source):
                    title = state.notebookTitle(for: source) ?? block.title
                    status = state.notebookStatus(for: source)
                    snapshot = try capture(source, in: state)
                }
                var section = "## \(escaped(title))\n\nStatus: \(status.label)"
                switch snapshot {
                case .result(_, let markdown):
                    section += "\n\n" + markdown
                case .figure(let png):
                    let name = "\(block.id.uuidString.lowercased()).png"
                    assets[name] = png
                    section += "\n\n![\(escaped(title))](figures/\(name))"
                }
                sections.append(section)
            } catch {
                issues.append("\(index + 1). \(block.title): \(error.localizedDescription)")
            }
        }
        guard issues.isEmpty else {
            throw EditError("Refresh or restore these sources, or remove their blocks, before exporting:\n"
                + issues.joined(separator: "\n"))
        }
        return NotebookExportPacket(markdown: sections.joined(separator: "\n\n") + "\n", assets: assets)
    }

    static func capture(_ source: NotebookBlock.Source, in state: ProjectState) throws -> NotebookBlock.Snapshot {
        let status = state.notebookStatus(for: source)
        guard status.canCapture else { throw EditError(status.label) }
        switch source {
        case .result(let id):
            guard let card = state.results.first(where: { $0.id == id }) else {
                throw EditError("The result was removed.")
            }
            return .result(summary: resultSummary(card, in: state), markdown: resultMarkdown(card, in: state))
        case .figure(let id):
            guard let figure = state.figures[id] else { throw EditError("The figure was removed.") }
            let png = FigureExport.png(SceneBuilder.build(figure, data: state))
            guard !png.isEmpty else { throw EditError("The figure could not be rendered.") }
            return .figure(png: png)
        }
    }

    static func resultSummary(_ card: ResultCard, in state: ProjectState) -> String {
        (metadata(card, in: state) + values(card.result)).joined(separator: "\n")
    }

    private static func resultMarkdown(_ card: ResultCard, in state: ProjectState) -> String {
        var report = (metadata(card, in: state) + values(card.result)).map { "- \(escaped($0))" }
            .joined(separator: "\n")
        if let settings = card.result.provenance?.settings ?? card.derivation.flatMap({ state.derivations[$0]?.spec }) {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.nonConformingFloatEncodingStrategy = .convertToString(
                positiveInfinity: "Infinity", negativeInfinity: "-Infinity", nan: "NaN")
            if let data = try? encoder.encode(settings), let json = String(data: data, encoding: .utf8) {
                report += "\n\nSettings:\n\n```json\n\(json)\n```"
            }
        }
        return report
    }

    private static func metadata(_ card: ResultCard, in state: ProjectState) -> [String] {
        let provenance = card.result.provenance
        let settings = provenance?.settings ?? card.derivation.flatMap { state.derivations[$0]?.spec }
        var lines = ["Method: \(provenance?.method ?? card.title)"]
        if let input = settings.flatMap({ AnalysisInputReference(spec: $0) }),
            let table = state.tables[input.table]
        {
            let columns = input.columns.compactMap { id -> String? in
                guard let column = table.columns.first(where: { $0.id == id }) else { return nil }
                let name = provenance?.inputs[id]?.name ?? column.name
                return column.unit.isEmpty ? name : "\(name) (\(column.unit))"
            }
            lines.append("Source: \(([table.name] + columns).joined(separator: " · "))")
        } else if let provenance, !provenance.inputs.isEmpty {
            lines.append("Source: \(provenance.inputs.values.map(\.name).sorted().joined(separator: ", "))")
        }
        if let date = card.result.lastComputedAt {
            lines.append("Last computed: \(ISO8601DateFormatter().string(from: date))")
        } else if let date = card.createdAt {
            lines.append("History entry created: \(ISO8601DateFormatter().string(from: date))")
        }
        if let provenance { lines.append("Analysis revision: \(provenance.runRevision)") }
        if card.result.study == nil, let counts = state.notebookFitCounts(card) {
            lines.append("Rows: \(counts.used) used, \(counts.excluded) excluded")
        }
        return lines
    }

    static func figurePNG(_ figure: Figure, in state: ProjectState, dpi: Double = 300) -> Data {
        FigureExport.png(SceneBuilder.build(figure, data: state), dpi: dpi)
    }

    private static func values(_ result: AnalysisResult) -> [String] {
        func number(_ value: Double) -> String { value.isFinite ? String(value) : "Not available" }
        func quantity(_ label: String, _ value: Double, _ unit: String?) -> String {
            "\(label): \(number(value))" + (unit.flatMap { $0.isEmpty ? nil : " \($0)" } ?? "")
        }
        var lines: [String] = []
        if let study = result.study {
            if let estimate = study.estimate {
                lines.append(quantity(estimate.label, estimate.value, estimate.unit))
                if let low = estimate.lower, let high = estimate.upper, let level = estimate.level {
                    lines.append("\(ResultFormatter.formatNumber(level * 100))% CI: \(number(low)) to \(number(high))"
                        + (estimate.unit.map { " \($0)" } ?? ""))
                }
            }
            for value in study.quantities + study.effectSizes {
                lines.append(quantity(value.label, value.value, value.unit))
            }
            for test in study.tests {
                var line = "\(test.name): \(number(test.statistic))"
                if let df = test.df { line += ", df = \(number(df))" }
                if let p = test.pValue { line += ", p = \(number(p))" }
                lines.append(line)
            }
            for group in study.groups {
                var line = "\(group.label): n = \(group.n)"
                if let mean = group.mean { line += ", mean = \(number(mean))" }
                if let sd = group.sd { line += ", SD = \(number(sd))" }
                if let median = group.median { line += ", median = \(number(median))" }
                lines.append(line)
            }
            let counts = study.counts
            lines.append("Rows: \(counts.used) used, \(counts.total - counts.used) excluded (\(counts.total) total)")
            for (reason, count) in counts.excluded.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
                lines.append("Excluded (\(reason.rawValue)): \(count)")
            }
            lines += study.warnings.map { "Warning: \($0.message)" }
        }
        lines += result.parameters.map { parameter in
            let value = quantity(parameter.name, parameter.value, nil)
            return parameter.error.isFinite ? "\(value) ± \(number(parameter.error))" : value
        }
        lines += result.statistics.sorted(by: { $0.key < $1.key }).map { quantity($0.key, $0.value, nil) }
        if !result.message.isEmpty { lines.append(result.message) }
        return lines
    }

    private static func escaped(_ text: String) -> String {
        let punctuation = "\\`*_{}[]<>()#+-.!|"
        return text.components(separatedBy: .newlines).joined(separator: " ").reduce(into: "") { result, char in
            if punctuation.contains(char) { result.append("\\") }
            result.append(char)
        }
    }
}

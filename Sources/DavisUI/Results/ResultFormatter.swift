import DavisCore
import Foundation

/// Pure formatters for `ResultCard` copy actions (UI §14, part-2 M6):
/// plain text, Markdown table, and LaTeX `tabular`.
public enum ResultFormatter {
    private static let numberFormat: ColumnFormat = .automatic(significant: 6)

    /// Formats a single numeric value with ASCII minus for clipboard portability.
    public static func formatNumber(_ value: Double) -> String {
        guard !value.isNaN else { return "" }
        return CellFormatter.display(value, format: numberFormat)
            .replacingOccurrences(of: "−", with: "-")
    }

    /// Plain-text summary of a result card.
    public static func plainText(_ card: ResultCard) -> String {
        if let study = card.result.study {
            return ([card.title] + StudyReadout.textRows(study)).joined(separator: "\n")
        }
        var lines: [String] = [card.title]
        for p in card.result.parameters {
            if p.error.isNaN {
                lines.append("\(p.name) = \(formatNumber(p.value))")
            } else {
                lines.append("\(p.name) = \(formatNumber(p.value)) ± \(formatNumber(p.error))")
            }
        }
        let stats = sortedStatistics(card.result.statistics)
        if !stats.isEmpty {
            lines.append(stats.map { "\($0.key) = \(formatNumber($0.value))" }.joined(separator: ", "))
        }
        if !card.result.message.isEmpty {
            lines.append(card.result.message)
        }
        return lines.joined(separator: "\n")
    }

    /// Markdown table representation of a result card.
    public static func markdown(_ card: ResultCard) -> String {
        if let study = card.result.study {
            return (["### \(card.title)", ""] + StudyReadout.textRows(study).map { "- \($0)" }).joined(separator: "\n")
        }
        var lines: [String] = ["### \(card.title)", ""]
        let hasError = card.result.parameters.contains { !$0.error.isNaN }
        if !card.result.parameters.isEmpty {
            if hasError {
                lines.append("| Parameter | Value | Error |")
                lines.append("| --- | ---: | ---: |")
                for p in card.result.parameters {
                    let err = p.error.isNaN ? "" : formatNumber(p.error)
                    lines.append("| \(p.name) | \(formatNumber(p.value)) | \(err) |")
                }
            } else {
                lines.append("| Parameter | Value |")
                lines.append("| --- | ---: |")
                for p in card.result.parameters {
                    lines.append("| \(p.name) | \(formatNumber(p.value)) |")
                }
            }
        }
        let stats = sortedStatistics(card.result.statistics)
        if !stats.isEmpty {
            if !card.result.parameters.isEmpty { lines.append("") }
            lines.append(
                stats.map { "\($0.key) = \(formatNumber($0.value))" }.joined(separator: " · "))
        }
        if !card.result.message.isEmpty {
            lines.append("")
            lines.append(card.result.message)
        }
        return lines.joined(separator: "\n")
    }

    /// LaTeX `tabular` representation of a result card.
    public static func latex(_ card: ResultCard) -> String {
        if let study = card.result.study {
            let rows = StudyReadout.textRows(study).map { escapeLatex($0) + " \\\\" }
            return (["% \(card.title)", "\\begin{tabular}{l}"] + rows + ["\\end{tabular}"]).joined(separator: "\n")
        }
        let hasError = card.result.parameters.contains { !$0.error.isNaN }
        var lines: [String] = ["% \(card.title)"]
        if hasError {
            lines.append("\\begin{tabular}{lrr}")
            lines.append("\\hline")
            lines.append("Parameter & Value & Error \\\\")
            lines.append("\\hline")
            for p in card.result.parameters {
                let err = p.error.isNaN ? "" : formatNumber(p.error)
                lines.append("\(escapeLatex(p.name)) & \(formatNumber(p.value)) & \(err) \\\\")
            }
        } else {
            lines.append("\\begin{tabular}{lr}")
            lines.append("\\hline")
            lines.append("Parameter & Value \\\\")
            lines.append("\\hline")
            for p in card.result.parameters {
                lines.append("\(escapeLatex(p.name)) & \(formatNumber(p.value)) \\\\")
            }
        }
        lines.append("\\hline")
        lines.append("\\end{tabular}")
        return lines.joined(separator: "\n")
    }

    private static func sortedStatistics(_ stats: [String: Double]) -> [(key: String, value: Double)] {
        stats.sorted { $0.key < $1.key }
    }

    private static func escapeLatex(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\textbackslash{}")
            .replacingOccurrences(of: "_", with: "\\_")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "&", with: "\\&")
            .replacingOccurrences(of: "#", with: "\\#")
    }
}

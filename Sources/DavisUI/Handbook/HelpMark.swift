import Foundation

public struct HelpHeading: Equatable {
    public let level: Int
    public let text: String
    public let anchor: String
}

/// Parsed front matter + body blocks for a Handbook Markdown page
/// (docs/04-instruction-and-samples.md §6.1).
public struct HelpDocument: Equatable {
    public let id: String
    public let title: String
    public let summary: String
    public let keywords: [String]
    public let blocks: [HelpBlock]
    public let headings: [HelpHeading]
    public let plainText: String
    public let rawMarkdown: String
}

public enum HelpBlock: Equatable {
    case heading(level: Int, text: String, anchor: String)
    case paragraph([HelpInline])
    case bulletList([[HelpInline]])
    case numberedList([[HelpInline]])
    case codeBlock(String)
    case image(alt: String, name: String)
    case table(headers: [[HelpInline]], rows: [[[HelpInline]]])
    case callout(kind: String, body: [HelpInline])
}

public enum HelpInline: Equatable {
    case text(String)
    case bold(String)
    case italic(String)
    case code(String)
    case link(text: String, target: HelpLinkTarget)
}

public enum HelpLinkTarget: Equatable {
    case page(id: String, anchor: String?)
    case sample(String)
    case tutorial(String)
    case command(String)
    case external(String)
}

public enum HelpMark {
    public static func anchor(for heading: String) -> String {
        let lower = heading.lowercased()
        var out = ""
        var prevDash = false
        for ch in lower {
            if ch.isLetter || ch.isNumber {
                out.append(ch)
                prevDash = false
            } else if !prevDash && !out.isEmpty {
                out.append("-")
                prevDash = true
            }
        }
        while out.hasSuffix("-") { out.removeLast() }
        return out
    }

    public static func parse(id: String, markdown: String) -> HelpDocument {
        let lines = markdown.replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        var idx = 0
        var title = ""
        var summary = ""
        var keywords: [String] = []

        if idx < lines.count && lines[idx].trimmingCharacters(in: .whitespaces) == "---" {
            idx += 1
            while idx < lines.count && lines[idx].trimmingCharacters(in: .whitespaces) != "---" {
                let line = lines[idx]
                if let colon = line.firstIndex(of: ":") {
                    let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                    let val = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                    switch key {
                    case "title": title = val
                    case "summary": summary = val
                    case "keywords":
                        keywords = val.split(separator: ",")
                            .map { $0.trimmingCharacters(in: .whitespaces) }
                            .filter { !$0.isEmpty }
                    default: break
                    }
                }
                idx += 1
            }
            if idx < lines.count { idx += 1 }
        }

        var blocks: [HelpBlock] = []
        var headings: [HelpHeading] = []
        var plainParts: [String] = []

        while idx < lines.count {
            let line = lines[idx]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                idx += 1
                continue
            }

            // Fenced code block
            if trimmed.hasPrefix("```") {
                idx += 1
                var codeLines: [String] = []
                while idx < lines.count && !lines[idx].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    codeLines.append(lines[idx])
                    idx += 1
                }
                if idx < lines.count { idx += 1 }
                let code = codeLines.joined(separator: "\n")
                blocks.append(.codeBlock(code))
                plainParts.append(code)
                continue
            }

            // Headings
            if trimmed.hasPrefix("### ") {
                let text = String(trimmed.dropFirst(4))
                let anc = anchor(for: text)
                blocks.append(.heading(level: 3, text: text, anchor: anc))
                headings.append(HelpHeading(level: 3, text: text, anchor: anc))
                plainParts.append(text)
                idx += 1
                continue
            }
            if trimmed.hasPrefix("## ") {
                let text = String(trimmed.dropFirst(3))
                let anc = anchor(for: text)
                blocks.append(.heading(level: 2, text: text, anchor: anc))
                headings.append(HelpHeading(level: 2, text: text, anchor: anc))
                plainParts.append(text)
                idx += 1
                continue
            }
            if trimmed.hasPrefix("# ") {
                let text = String(trimmed.dropFirst(2))
                let anc = anchor(for: text)
                blocks.append(.heading(level: 1, text: text, anchor: anc))
                headings.append(HelpHeading(level: 1, text: text, anchor: anc))
                plainParts.append(text)
                idx += 1
                continue
            }

            // Image
            if trimmed.hasPrefix("![") && trimmed.hasSuffix(")"),
                let mid = trimmed.range(of: "](")
            {
                let alt = String(trimmed[trimmed.index(trimmed.startIndex, offsetBy: 2)..<mid.lowerBound])
                let name = String(trimmed[mid.upperBound..<trimmed.index(before: trimmed.endIndex)])
                blocks.append(.image(alt: alt, name: name))
                plainParts.append(alt)
                idx += 1
                continue
            }

            // Callout (> **Tip** ... or > **Note** ...)
            if trimmed.hasPrefix("> ") {
                var calloutLines: [String] = []
                while idx < lines.count {
                    let t = lines[idx].trimmingCharacters(in: .whitespaces)
                    if t.hasPrefix("> ") {
                        calloutLines.append(String(t.dropFirst(2)))
                        idx += 1
                    } else if t == ">" {
                        calloutLines.append("")
                        idx += 1
                    } else {
                        break
                    }
                }
                let joined = calloutLines.joined(separator: " ")
                var kind = "Note"
                var bodyStr = joined
                if joined.hasPrefix("**Tip**") {
                    kind = "Tip"
                    bodyStr = joined.dropFirst(7).trimmingCharacters(in: .whitespaces)
                } else if joined.hasPrefix("**Note**") {
                    kind = "Note"
                    bodyStr = joined.dropFirst(8).trimmingCharacters(in: .whitespaces)
                }
                blocks.append(.callout(kind: kind, body: parseInlines(bodyStr)))
                plainParts.append(bodyStr)
                continue
            }

            // Pipe table
            if trimmed.hasPrefix("|") && trimmed.hasSuffix("|") && idx + 1 < lines.count,
                lines[idx + 1].trimmingCharacters(in: .whitespaces).hasPrefix("|"),
                lines[idx + 1].contains("---")
            {
                let headers = splitTableRow(trimmed).map(parseInlines)
                idx += 2
                var rows: [[[HelpInline]]] = []
                while idx < lines.count {
                    let rowLine = lines[idx].trimmingCharacters(in: .whitespaces)
                    guard rowLine.hasPrefix("|") && rowLine.hasSuffix("|") else { break }
                    rows.append(splitTableRow(rowLine).map(parseInlines))
                    idx += 1
                }
                blocks.append(.table(headers: headers, rows: rows))
                plainParts.append(trimmed)
                continue
            }

            // Bullet list
            if trimmed.hasPrefix("- ") {
                var items: [[HelpInline]] = []
                while idx < lines.count {
                    let t = lines[idx].trimmingCharacters(in: .whitespaces)
                    guard t.hasPrefix("- ") else { break }
                    let text = String(t.dropFirst(2))
                    items.append(parseInlines(text))
                    plainParts.append(text)
                    idx += 1
                }
                blocks.append(.bulletList(items))
                continue
            }

            // Numbered list
            if isNumberedItem(trimmed) != nil {
                var items: [[HelpInline]] = []
                while idx < lines.count {
                    let t = lines[idx].trimmingCharacters(in: .whitespaces)
                    guard let text = isNumberedItem(t) else { break }
                    items.append(parseInlines(text))
                    plainParts.append(text)
                    idx += 1
                }
                blocks.append(.numberedList(items))
                continue
            }

            // Paragraph
            var paraLines: [String] = []
            while idx < lines.count {
                let t = lines[idx].trimmingCharacters(in: .whitespaces)
                if t.isEmpty || t.hasPrefix("#") || t.hasPrefix("```") || t.hasPrefix("> ")
                    || t.hasPrefix("- ") || t.hasPrefix("![") || t.hasPrefix("|")
                    || isNumberedItem(t) != nil
                {
                    break
                }
                paraLines.append(t)
                idx += 1
            }
            let text = paraLines.joined(separator: " ")
            blocks.append(.paragraph(parseInlines(text)))
            plainParts.append(text)
        }

        return HelpDocument(
            id: id, title: title, summary: summary, keywords: keywords,
            blocks: blocks, headings: headings,
            plainText: plainParts.joined(separator: "\n"),
            rawMarkdown: markdown)
    }

    private static func isNumberedItem(_ line: String) -> String? {
        var i = line.startIndex
        while i < line.endIndex && line[i].isNumber { i = line.index(after: i) }
        guard i > line.startIndex, i < line.endIndex, line[i] == "." else { return nil }
        let afterDot = line.index(after: i)
        guard afterDot < line.endIndex, line[afterDot] == " " else { return nil }
        return String(line[line.index(after: afterDot)...])
    }

    private static func splitTableRow(_ line: String) -> [String] {
        var inner = line
        if inner.hasPrefix("|") { inner.removeFirst() }
        if inner.hasSuffix("|") { inner.removeLast() }
        return inner.split(separator: "|", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
    }

    public static func parseInlines(_ input: String) -> [HelpInline] {
        var result: [HelpInline] = []
        var buffer = ""
        let chars = Array(input)
        var i = 0

        func flush() {
            if !buffer.isEmpty {
                result.append(.text(buffer))
                buffer = ""
            }
        }

        while i < chars.count {
            // Code span `...`
            if chars[i] == "`", let end = chars[(i + 1)...].firstIndex(of: "`") {
                flush()
                result.append(.code(String(chars[(i + 1)..<end])))
                i = end + 1
                continue
            }
            // Bold **...**
            if i + 1 < chars.count && chars[i] == "*" && chars[i + 1] == "*" {
                if let end = findDoubleStar(chars, from: i + 2) {
                    flush()
                    result.append(.bold(String(chars[(i + 2)..<end])))
                    i = end + 2
                    continue
                }
            }
            // Italic *...*
            if chars[i] == "*", let end = chars[(i + 1)...].firstIndex(of: "*"), end > i + 1 {
                flush()
                result.append(.italic(String(chars[(i + 1)..<end])))
                i = end + 1
                continue
            }
            // Link [text](target)
            if chars[i] == "[",
                let closeBracket = chars[(i + 1)...].firstIndex(of: "]"),
                closeBracket + 1 < chars.count,
                chars[closeBracket + 1] == "(",
                let closeParen = chars[(closeBracket + 2)...].firstIndex(of: ")")
            {
                flush()
                let label = String(chars[(i + 1)..<closeBracket])
                let rawTarget = String(chars[(closeBracket + 2)..<closeParen])
                result.append(.link(text: label, target: parseTarget(rawTarget)))
                i = closeParen + 1
                continue
            }
            buffer.append(chars[i])
            i += 1
        }
        flush()
        return result
    }

    private static func findDoubleStar(_ chars: [Character], from start: Int) -> Int? {
        var j = start
        while j + 1 < chars.count {
            if chars[j] == "*" && chars[j + 1] == "*" { return j }
            j += 1
        }
        return nil
    }

    private static func parseTarget(_ raw: String) -> HelpLinkTarget {
        if raw.hasPrefix("davis://sample/") {
            return .sample(String(raw.dropFirst("davis://sample/".count)))
        }
        if raw.hasPrefix("davis://tutorial/") {
            return .tutorial(String(raw.dropFirst("davis://tutorial/".count)))
        }
        if raw.hasPrefix("davis://command/") {
            return .command(String(raw.dropFirst("davis://command/".count)))
        }
        if raw.hasPrefix("http://") || raw.hasPrefix("https://") {
            return .external(raw)
        }
        if let hash = raw.firstIndex(of: "#") {
            let page = String(raw[..<hash])
            let anchor = String(raw[raw.index(after: hash)...])
            return .page(id: page, anchor: anchor.isEmpty ? nil : anchor)
        }
        return .page(id: raw, anchor: nil)
    }
}

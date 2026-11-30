import Foundation
import Testing

/// M7 Polish audit: checks every `String(localized: "...")` literal across `Sources/`
/// against UI design §15 (no trailing "!", no "Please"), plus AGENTS.md code hygiene rules
/// (files under 400 lines, no `print(` in library targets).
@Suite("PolishAuditTests")
struct PolishAuditTests {
    private func sourcesRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources")
    }

    private func allSwiftFiles(under root: URL) -> [URL] {
        guard let en = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return [] }
        var out: [URL] = []
        for case let url as URL in en where url.pathExtension == "swift" {
            out.append(url)
        }
        return out.sorted { $0.path < $1.path }
    }

    @Test func localizedStringsFollowSection15Wording() throws {
        let root = sourcesRoot()
        let files = allSwiftFiles(under: root)
        #expect(!files.isEmpty)
        let regex = try NSRegularExpression(pattern: #"String\(localized:\s*"([^"]*)"\)"#)
        var violations: [String] = []
        var totalChecked = 0

        for url in files {
            let text = try String(contentsOf: url, encoding: .utf8)
            let range = NSRange(text.startIndex..., in: text)
            for match in regex.matches(in: text, range: range) {
                guard let r = Range(match.range(at: 1), in: text) else { continue }
                let literal = String(text[r])
                totalChecked += 1
                let trimmed = literal.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.hasSuffix("!") {
                    violations.append("\(url.lastPathComponent): trailing '!' in \"\(literal)\"")
                }
                if trimmed.range(of: #"\bplease\b"#, options: [.regularExpression, .caseInsensitive]) != nil {
                    violations.append("\(url.lastPathComponent): 'Please' in \"\(literal)\"")
                }
            }
        }
        #expect(totalChecked > 100)
        #expect(violations.isEmpty, Comment(rawValue: violations.joined(separator: "\n")))
    }

    @Test func allSourceFilesAreUnder400LinesAndLibrariesHaveNoPrint() throws {
        let root = sourcesRoot()
        let files = allSwiftFiles(under: root)
        let libraryDirs = ["DavisNumerics", "DavisFormula", "DavisCore", "DavisIO", "DavisPlot", "DavisUI"]
        var overLimit: [String] = []
        var prints: [String] = []

        for url in files {
            let text = try String(contentsOf: url, encoding: .utf8)
            let lineCount = text.split(separator: "\n", omittingEmptySubsequences: false).count
            if lineCount > 400 {
                overLimit.append("\(url.lastPathComponent): \(lineCount) lines")
            }
            let rel = url.path.replacingOccurrences(of: root.path + "/", with: "")
            if libraryDirs.contains(where: { rel.hasPrefix($0 + "/") }) {
                var inMultilineString = false
                for (idx, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                    let s = line.trimmingCharacters(in: .whitespaces)
                    if s.contains("\"\"\"") {
                        let count = s.components(separatedBy: "\"\"\"").count - 1
                        if count % 2 == 1 { inMultilineString.toggle() }
                        continue
                    }
                    if inMultilineString { continue }
                    if s.hasPrefix("//") || s.hasPrefix("*") || s.hasPrefix("///") { continue }
                    let stripped = s.replacingOccurrences(
                        of: #""([^"\\]|\\.)*""#, with: "", options: .regularExpression)
                    if stripped.hasPrefix("print(") || stripped.contains(" print(") {
                        prints.append("\(rel):\(idx + 1)")
                    }
                }
            }
        }
        #expect(overLimit.isEmpty, Comment(rawValue: overLimit.joined(separator: "\n")))
        #expect(prints.isEmpty, Comment(rawValue: prints.joined(separator: "\n")))
    }

    @Test func noDirectBundleModuleOutsideResourcesHelper() throws {
        let root = sourcesRoot()
        let files = allSwiftFiles(under: root)
        var offenders: [String] = []
        for url in files where url.lastPathComponent != "Resources.swift" {
            let text = try String(contentsOf: url, encoding: .utf8)
            if text.contains("Bundle.module") {
                offenders.append(url.lastPathComponent)
            }
        }
        #expect(offenders.isEmpty, Comment(rawValue: offenders.joined(separator: ", ")))
    }

    @Test func onlyWelcomePresentsAtLaunch() throws {
        let app = sourcesRoot().appendingPathComponent("DavisApp/App.swift")
        let source = try String(contentsOf: app, encoding: .utf8)
        let documentScene = try #require(source.range(
            of: #"(?ms)^        DocumentGroup\(.*?^        }\n(?:        \.[^\n]*\n)*"#,
            options: .regularExpression))
        let welcomeScene = try #require(source.range(
            of: #"(?ms)^        Window\([^\n]*id: "welcome"\).*?^        }\n(?:        \.[^\n]*\n)*"#,
            options: .regularExpression))
        #expect(source[documentScene].contains(".defaultLaunchBehavior(.suppressed)"))
        #expect(source[welcomeScene].contains(".defaultLaunchBehavior(.presented)"))
    }
}

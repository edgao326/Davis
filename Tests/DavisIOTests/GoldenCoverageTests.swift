import DavisTestSupport
import Foundation
import Testing

/// Part-1 done criterion: every top-level group in numeric-goldens.json is
/// read by at least one test. Verified by scanning the test sources for a
/// `"group.` or `"group"` literal (this file never contains one, so it cannot
/// satisfy itself).
@Test func everyGoldenGroupIsReadBySomeTest() throws {
    let testsDir = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
    let thisFile = URL(fileURLWithPath: #filePath).lastPathComponent
    let files = try FileManager.default.contentsOfDirectory(
        at: testsDir, includingPropertiesForKeys: nil
    )
    .flatMap { suite -> [URL] in
        (try? FileManager.default.contentsOfDirectory(
            at: suite, includingPropertiesForKeys: nil)) ?? []
    }
    .filter { $0.pathExtension == "swift" && $0.lastPathComponent != thisFile }
    var unread: [String] = []
    // `_about` is metadata, not a data group.
    for group in Goldens.topLevelGroups where !group.hasPrefix("_") {
        let used = files.contains { url in
            guard let source = try? String(contentsOf: url, encoding: .utf8) else {
                return false
            }
            return source.contains("\"\(group).") || source.contains("\"\(group)\"")
        }
        if !used { unread.append(group) }
    }
    #expect(unread.isEmpty, "golden groups never read: \(unread)")
}

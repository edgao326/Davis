import Foundation

/// One line per open/save event, appended to
/// `~/Library/Logs/Davis/events.log` when the `DebugEventLog` default is on —
/// used by automated launch checks (part-2 brief M0).
public enum EventLog {
    public static var logURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/Davis/events.log")
    }

    public static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: "DebugEventLog")
    }

    public static func record(_ line: String) {
        guard isEnabled else { return }
        let url = logURL
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let entry = line + "\n"
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(Data(entry.utf8))
            try? handle.close()
        } else {
            try? Data(entry.utf8).write(to: url)
        }
    }
}

import Foundation

public struct PythonInterpreterInfo: Equatable, Sendable {
    public let path: String
    public let version: String
    public let major: Int
    public let minor: Int
}

/// Discovers a usable Python 3.9+ interpreter (docs/03-architecture.md §13).
public enum PythonLocator {
    public static func candidatePaths(settingsPath: String = "") -> [String] {
        var list: [String] = []
        let trimmed = settingsPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return [trimmed]
        }
        if let env = ProcessInfo.processInfo.environment["DAVIS_PYTHON"], !env.isEmpty {
            list.append(env)
        }
        list.append("/opt/homebrew/bin/python3")
        list.append("/usr/local/bin/python3")
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        list.append("\(home)/.pyenv/shims/python3")
        list.append("/usr/bin/python3")
        return list
    }

    public static func locate(settingsPath: String = "") -> PythonInterpreterInfo? {
        for path in candidatePaths(settingsPath: settingsPath) {
            if let info = probe(path: path) {
                return info
            }
        }
        return nil
    }

    public static func probe(path: String) -> PythonInterpreterInfo? {
        guard FileManager.default.isExecutableFile(atPath: path) else { return nil }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
        proc.arguments = ["-c", "import sys; print(f'{sys.version_info[0]}.{sys.version_info[1]}.{sys.version_info[2]}')"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
        } catch {
            return nil
        }
        let deadline = Date().addingTimeInterval(3.0)
        while proc.isRunning && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.02)
        }
        if proc.isRunning {
            proc.terminate()
            return nil
        }
        guard proc.terminationStatus == 0 else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard let str = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        else { return nil }
        let parts = str.split(separator: ".").compactMap { Int($0) }
        guard parts.count >= 2 else { return nil }
        let major = parts[0]
        let minor = parts[1]
        guard major > 3 || (major == 3 && minor >= 9) else { return nil }
        return PythonInterpreterInfo(path: path, version: str, major: major, minor: minor)
    }

    /// Finds the directory containing `davis_host.py` and `davis.py`.
    public static func supportDirectory() -> URL? {
        // 1. Inside app bundle: Contents/Resources/python
        if let res = Bundle.main.resourceURL?.appendingPathComponent("python"),
            FileManager.default.fileExists(atPath: res.appendingPathComponent("davis_host.py").path)
        {
            return res
        }
        // 2. Relative to current working directory: Support/python
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Support/python")
        if FileManager.default.fileExists(atPath: cwd.appendingPathComponent("davis_host.py").path) {
            return cwd
        }
        // 3. Walk up from #filePath to repository root
        var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        for _ in 0..<6 {
            let candidate = dir.appendingPathComponent("Support/python")
            if FileManager.default.fileExists(
                atPath: candidate.appendingPathComponent("davis_host.py").path)
            {
                return candidate
            }
            dir = dir.deletingLastPathComponent()
        }
        return nil
    }
}

import Foundation

public struct ConsoleEntry: Identifiable, Equatable {
    public enum Kind: Equatable {
        case command
        case stdout
        case stderr
        case info
    }

    public let id: UUID
    public let kind: Kind
    public let text: String

    public init(id: UUID = UUID(), kind: Kind, text: String) {
        self.id = id
        self.kind = kind
        self.text = text
    }
}

public struct PythonExecResult: Equatable, Sendable {
    public enum Status: String, Equatable, Sendable {
        case ok
        case error
        case interrupted
    }

    public let status: Status
    public let traceback: String?
    public let stdout: String
    public let stderr: String

    public init(status: Status, traceback: String? = nil, stdout: String = "", stderr: String = "") {
        self.status = status
        self.traceback = traceback
        self.stdout = stdout
        self.stderr = stderr
    }
}

public enum BridgeError: Error, LocalizedError {
    case pythonNotFound
    case supportFilesMissing
    case notRunning
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case .pythonNotFound: return "No Python 3.9+ interpreter was found."
        case .supportFilesMissing: return "Python support scripts are missing."
        case .notRunning: return "Python bridge is not running."
        case .invalidResponse: return "Invalid response from Python host."
        }
    }
}

import DavisCore
import Foundation
import Observation

/// Manages the out-of-process Python 3 host (`davis_host.py`) over JSON-RPC 2.0
/// (docs/03-architecture.md §13). Each `exec` commits all project mutations in one
/// `perform("Run Script")` undo step.
@Observable
public final class PythonBridge {
    public private(set) var interpreter: PythonInterpreterInfo?
    public private(set) var isRunning = false
    public private(set) var isExecuting = false
    public private(set) var entries: [ConsoleEntry] = []

    private var process: Process?
    private var stdinPipe: Pipe?
    private var stdoutPipe: Pipe?
    private var lineBuffer = Data()
    private var nextID = 0
    private let settingsPath: () -> String
    private weak var project: ProjectModel?

    private var activeContinuation: CheckedContinuation<PythonExecResult, Never>?
    private var activeRequestID: Int?
    private var activeStdout = ""
    private var activeStderr = ""
    private var workingState: ProjectState?
    private var stateDirty = false

    public init(
        project: ProjectModel? = nil,
        settingsPath: @escaping () -> String = { "" }
    ) {
        self.project = project
        self.settingsPath = settingsPath
        self.interpreter = PythonLocator.locate(settingsPath: settingsPath())
    }

    deinit {
        shutdown()
    }

    public func refreshInterpreter() {
        interpreter = PythonLocator.locate(settingsPath: settingsPath())
    }

    public func clearOutput() {
        entries.removeAll()
    }

    public func startIfNeeded() throws {
        if isRunning, let p = process, p.isRunning { return }
        guard let info = PythonLocator.locate(settingsPath: settingsPath()) else {
            interpreter = nil
            throw BridgeError.pythonNotFound
        }
        interpreter = info
        guard let support = PythonLocator.supportDirectory() else {
            throw BridgeError.supportFilesMissing
        }
        let hostScript = support.appendingPathComponent("davis_host.py").path

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: info.path)
        proc.arguments = ["-u", hostScript]
        var env = ProcessInfo.processInfo.environment
        let existingPP = env["PYTHONPATH"] ?? ""
        env["PYTHONPATH"] = existingPP.isEmpty ? support.path : "\(support.path):\(existingPP)"
        proc.environment = env

        let inPipe = Pipe()
        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardInput = inPipe
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        outPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let chunk = handle.availableData
            guard !chunk.isEmpty else { return }
            DispatchQueue.main.async {
                self?.consumeStdout(chunk)
            }
        }
        proc.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
                self?.handleTermination()
            }
        }

        try proc.run()
        self.process = proc
        self.stdinPipe = inPipe
        self.stdoutPipe = outPipe
        self.lineBuffer = Data()
        self.isRunning = true
    }

    public func exec(_ code: String, name: String = "<console>") async -> PythonExecResult {
        do {
            try startIfNeeded()
        } catch {
            let msg = error.localizedDescription
            entries.append(ConsoleEntry(kind: .stderr, text: msg))
            return PythonExecResult(status: .error, traceback: msg)
        }

        entries.append(ConsoleEntry(kind: .command, text: code))
        isExecuting = true
        activeStdout = ""
        activeStderr = ""
        workingState = project?.state
        stateDirty = false

        nextID += 1
        let reqID = nextID
        activeRequestID = reqID

        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": reqID,
            "method": "exec",
            "params": ["code": code, "name": name],
        ]

        return await withCheckedContinuation { continuation in
            self.activeContinuation = continuation
            self.sendJSON(payload)
        }
    }

    /// Sends SIGINT to interrupt a running script cleanly without killing the host.
    public func stop() {
        guard let proc = process, proc.isRunning else { return }
        kill(proc.processIdentifier, SIGINT)
    }

    public func restart() {
        shutdown()
        entries.append(ConsoleEntry(kind: .info, text: String(localized: "Python restarted.")))
        try? startIfNeeded()
    }

    public func shutdown() {
        stdoutPipe?.fileHandleForReading.readabilityHandler = nil
        if let proc = process, proc.isRunning {
            sendJSON(["jsonrpc": "2.0", "method": "shutdown"])
            proc.terminate()
        }
        process = nil
        stdinPipe = nil
        stdoutPipe = nil
        isRunning = false
        isExecuting = false
        if let cont = activeContinuation {
            activeContinuation = nil
            cont.resume(returning: PythonExecResult(status: .interrupted, stdout: activeStdout, stderr: activeStderr))
        }
    }

    private func sendJSON(_ object: [String: Any]) {
        guard let stdin = stdinPipe,
            let data = try? JSONSerialization.data(withJSONObject: object)
        else { return }
        var line = data
        line.append(0x0A)
        try? stdin.fileHandleForWriting.write(contentsOf: line)
    }

    private func consumeStdout(_ chunk: Data) {
        lineBuffer.append(chunk)
        while let nl = lineBuffer.firstIndex(of: 0x0A) {
            let lineData = lineBuffer[..<nl]
            lineBuffer = Data(lineBuffer[lineBuffer.index(after: nl)...])
            guard !lineData.isEmpty,
                let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any]
            else { continue }
            handleIncoming(obj)
        }
    }

    private func handleIncoming(_ msg: [String: Any]) {
        // 1. Notification from Python (output)
        if let method = msg["method"] as? String, msg["id"] == nil {
            if method == "output", let params = msg["params"] as? [String: Any],
                let text = params["text"] as? String
            {
                let stream = (params["stream"] as? String) ?? "stdout"
                if stream == "stderr" {
                    activeStderr += text
                    entries.append(ConsoleEntry(kind: .stderr, text: text))
                } else {
                    activeStdout += text
                    entries.append(ConsoleEntry(kind: .stdout, text: text))
                }
            }
            return
        }

        // 2. Request from Python (RPC call into Davis)
        if let method = msg["method"] as? String, let reqID = msg["id"] {
            let params = (msg["params"] as? [String: Any]) ?? [:]
            var state = workingState ?? project?.state ?? ProjectState()
            let before = state
            do {
                let result = try BridgeHandlers.handle(method: method, params: params, state: &state)
                if state != before {
                    workingState = state
                    stateDirty = true
                }
                sendJSON(["jsonrpc": "2.0", "id": reqID, "result": result])
            } catch {
                sendJSON([
                    "jsonrpc": "2.0",
                    "id": reqID,
                    "error": ["code": -32000, "message": error.localizedDescription],
                ])
            }
            return
        }

        // 3. Response to our exec request
        if let reqID = msg["id"] as? Int, reqID == activeRequestID {
            let res = (msg["result"] as? [String: Any]) ?? [:]
            let statusStr = (res["status"] as? String) ?? "ok"
            let status = PythonExecResult.Status(rawValue: statusStr) ?? .ok
            let tb = res["traceback"] as? String
            if let tb, !tb.isEmpty {
                entries.append(ConsoleEntry(kind: .stderr, text: tb))
            }
            if stateDirty, let finalState = workingState, let proj = project {
                _ = proj.perform(String(localized: "Run Script")) { state in
                    state = finalState
                }
            }
            workingState = nil
            stateDirty = false
            isExecuting = false
            activeRequestID = nil
            let execResult = PythonExecResult(
                status: status, traceback: tb, stdout: activeStdout, stderr: activeStderr)
            if let cont = activeContinuation {
                activeContinuation = nil
                cont.resume(returning: execResult)
            }
        }
    }

    private func handleTermination() {
        isRunning = false
        isExecuting = false
        if let cont = activeContinuation {
            activeContinuation = nil
            cont.resume(returning: PythonExecResult(status: .interrupted, stdout: activeStdout, stderr: activeStderr))
        }
    }
}

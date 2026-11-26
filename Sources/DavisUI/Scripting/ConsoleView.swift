import SwiftUI

/// Bottom-panel Python console tab (docs/02-ui-design.md §14).
public struct ConsoleView: View {
    let bridge: PythonBridge
    @State private var input = ""
    @State private var history: [String] = []
    @State private var historyIndex: Int?
    let forceNoPython: Bool

    public init(bridge: PythonBridge, forceNoPython: Bool = false) {
        self.bridge = bridge
        self.forceNoPython = forceNoPython
    }

    public var body: some View {
        if forceNoPython || bridge.interpreter == nil {
            noPythonView
        } else {
            activeConsole
        }
    }

    private var noPythonView: some View {
        VStack(spacing: DS.Space.m) {
            Image(systemName: "terminal")
                .font(DS.Fonts.welcomeTitle)
                .foregroundStyle(DS.secondaryLabel)
            Text(String(localized: "No Python 3 interpreter found"))
                .font(DS.Fonts.bodySemibold)
                .foregroundStyle(DS.label)
            Text(String(localized: "Install Python 3.9 or newer, or choose an interpreter in Settings."))
                .font(DS.Fonts.control)
                .foregroundStyle(DS.secondaryLabel)
            Button(String(localized: "Set Up Python…")) {
                LaunchCoordinator.shared.openHandbook(topic: "python.setup")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(DS.Space.xl)
        .background(DS.windowBackground)
    }

    private var activeConsole: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: DS.Space.xxs) {
                        ForEach(bridge.entries) { entry in
                            entryRow(entry)
                                .id(entry.id)
                        }
                    }
                    .padding(DS.Space.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .background(DS.textBackground)
                .onChange(of: bridge.entries.count) { _, _ in
                    if let last = bridge.entries.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
            Divider()
            inputBar
        }
    }

    private var headerBar: some View {
        HStack(spacing: DS.Space.s) {
            if let info = bridge.interpreter {
                Text("Python \(info.version)")
                    .font(DS.Fonts.control.monospacedDigit())
                    .foregroundStyle(DS.secondaryLabel)
            }
            Spacer()
            if bridge.isExecuting {
                Button(String(localized: "Stop")) {
                    bridge.stop()
                }
                .controlSize(.small)
            }
            Button(String(localized: "Clear")) {
                bridge.clearOutput()
            }
            .controlSize(.small)
            Button(String(localized: "Restart")) {
                bridge.restart()
            }
            .controlSize(.small)
        }
        .padding(.horizontal, DS.Space.m)
        .padding(.vertical, DS.Space.xs)
        .background(DS.controlBackground)
    }

    private func entryRow(_ entry: ConsoleEntry) -> some View {
        HStack(alignment: .top, spacing: DS.Space.xs) {
            if entry.kind == .command {
                Text(">>>")
                    .font(DS.Fonts.code)
                    .foregroundStyle(DS.accent)
            }
            Text(entry.text.trimmingCharacters(in: .newlines))
                .font(DS.Fonts.code)
                .foregroundStyle(entryColor(entry.kind))
                .textSelection(.enabled)
        }
    }

    private func entryColor(_ kind: ConsoleEntry.Kind) -> Color {
        switch kind {
        case .command: return DS.label
        case .stdout: return DS.label
        case .stderr: return DS.systemRed
        case .info: return DS.secondaryLabel
        }
    }

    private var inputBar: some View {
        HStack(spacing: DS.Space.s) {
            Text(">>>")
                .font(DS.Fonts.code)
                .foregroundStyle(DS.accent)
            TextField(String(localized: "Enter Python statement"), text: $input)
                .textFieldStyle(.plain)
                .font(DS.Fonts.code)
                .onSubmit { runCurrent() }
                .onKeyPress(.upArrow) {
                    stepHistory(-1)
                    return .handled
                }
                .onKeyPress(.downArrow) {
                    stepHistory(1)
                    return .handled
                }
            Button(String(localized: "Run")) { runCurrent() }
                .controlSize(.small)
                .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty || bridge.isExecuting)
        }
        .padding(.horizontal, DS.Space.m)
        .padding(.vertical, DS.Space.s)
        .background(DS.windowBackground)
    }

    private func runCurrent() {
        let code = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else { return }
        history.append(code)
        historyIndex = nil
        input = ""
        Task {
            _ = await bridge.exec(code)
        }
    }

    private func stepHistory(_ delta: Int) {
        guard !history.isEmpty else { return }
        if let idx = historyIndex {
            let next = idx + delta
            if next < 0 {
                historyIndex = 0
                input = history[0]
            } else if next >= history.count {
                historyIndex = nil
                input = ""
            } else {
                historyIndex = next
                input = history[next]
            }
        } else if delta < 0 {
            historyIndex = history.count - 1
            input = history[history.count - 1]
        }
    }
}

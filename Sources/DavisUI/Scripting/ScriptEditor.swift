import SwiftUI

/// Script note editor with Run / Stop header (docs/02-ui-design.md §11).
public struct ScriptEditor: View {
    let title: String
    @Binding var code: String
    let bridge: PythonBridge

    public init(title: String, code: Binding<String>, bridge: PythonBridge) {
        self.title = title
        _code = code
        self.bridge = bridge
    }

    public var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            TextEditor(text: $code)
                .font(DS.Fonts.code)
                .scrollContentBackground(.hidden)
                .padding(DS.Space.m)
                .background(DS.textBackground)
        }
    }

    private var header: some View {
        HStack(spacing: DS.Space.s) {
            Image(systemName: "doc.text")
                .foregroundStyle(DS.secondaryLabel)
            Text(title)
                .font(DS.Fonts.bodySemibold)
                .foregroundStyle(DS.label)

            if let info = bridge.interpreter {
                Text("Python \(info.version)")
                    .font(DS.Fonts.control.monospacedDigit())
                    .foregroundStyle(DS.secondaryLabel)
            } else {
                Button(String(localized: "Set Up Python…")) {
                    LaunchCoordinator.shared.openHandbook(topic: "python.setup")
                }
                .controlSize(.small)
                .buttonStyle(.link)
            }

            Spacer()

            if bridge.isExecuting {
                Button(String(localized: "Stop")) {
                    bridge.stop()
                }
                .controlSize(.small)
                .keyboardShortcut(".", modifiers: .command)
            }

            Button(String(localized: "Run")) {
                let script = code
                Task {
                    _ = await bridge.exec(script, name: title)
                }
            }
            .controlSize(.small)
            .buttonStyle(.borderedProminent)
            .keyboardShortcut("r", modifiers: .command)
            .disabled(bridge.interpreter == nil || bridge.isExecuting)
        }
        .padding(.horizontal, DS.Space.m)
        .padding(.vertical, DS.Space.s)
        .background(DS.controlBackground)
    }
}

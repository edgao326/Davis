import AppKit
import SwiftUI

/// One inspector section: a sentence-case title over stacked rows (UI §8.4).
public struct InspectorSection<Content: View>: View {
    let title: String
    let helpTopic: String?
    @ViewBuilder let content: () -> Content

    public init(
        title: String, helpTopic: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.helpTopic = helpTopic
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            HStack(spacing: DS.Space.xs) {
                Text(title).font(DS.Fonts.section)
                if let topic = helpTopic {
                    Button {
                        LaunchCoordinator.shared.openHandbook(topic: topic)
                    } label: {
                        Image(systemName: "info.circle")
                            .font(DS.Fonts.control)
                            .foregroundStyle(DS.secondaryLabel)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(localized: "Open in Handbook"))
                    .help(String(localized: "Open in Handbook"))
                }
            }
            VStack(spacing: DS.Space.xxs) { content() }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DS.Space.l)
        .padding(.bottom, DS.Space.m)
    }
}

/// One inspector row: an 88 pt label column in secondary colour + a small
/// control (UI §2.2/§8.4).
public struct InspectorRow<Content: View>: View {
    let label: String
    let alignment: VerticalAlignment
    @ViewBuilder let control: () -> Content

    public init(
        label: String, alignment: VerticalAlignment = .firstTextBaseline,
        @ViewBuilder control: @escaping () -> Content
    ) {
        self.label = label
        self.alignment = alignment
        self.control = control
    }

    public var body: some View {
        HStack(alignment: alignment, spacing: DS.Space.s) {
            Text(label)
                .font(DS.Fonts.control)
                .foregroundStyle(DS.secondaryLabel)
                .frame(width: DS.Size.inspectorLabel, alignment: .leading)
            control()
                .controlSize(.small)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct InspectorIntegerField: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack(spacing: DS.Space.xxs) {
            TextField(title, value: $value, format: .number.grouping(.never))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: DS.Size.inspectorInteger)
            Stepper(title, value: $value, in: range)
                .labelsHidden()
                .fixedSize()
        }
    }
}

struct InspectorPicker<Value: Equatable>: NSViewRepresentable {
    let title: String
    @Binding var selection: Value
    let options: [(Value, String)]

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton()
        button.controlSize = .small
        button.setAccessibilityLabel(title)
        button.target = context.coordinator
        button.action = #selector(Coordinator.select(_:))
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        let titles = options.map(\.1)
        if button.itemTitles != titles {
            button.removeAllItems()
            button.addItems(withTitles: titles)
        }
        button.selectItem(at: options.firstIndex { $0.0 == selection } ?? -1)
        context.coordinator.onSelect = { index in
            if options.indices.contains(index) {
                selection = options[index].0
            }
        }
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize, nsView: NSPopUpButton, context: Context
    ) -> CGSize? {
        let size = nsView.intrinsicContentSize
        return CGSize(width: proposal.width ?? size.width, height: size.height)
    }

    final class Coordinator: NSObject {
        var onSelect: ((Int) -> Void)?

        @objc func select(_ sender: NSPopUpButton) {
            onSelect?(sender.indexOfSelectedItem)
        }
    }
}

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
    @ViewBuilder let control: () -> Content

    public init(label: String, @ViewBuilder control: @escaping () -> Content) {
        self.label = label
        self.control = control
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Space.s) {
            Text(label)
                .font(DS.Fonts.control)
                .foregroundStyle(DS.secondaryLabel)
                .frame(width: DS.Size.inspectorLabel, alignment: .leading)
            control()
                .controlSize(.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

import AppKit
import SwiftUI

/// Native SwiftUI renderer for a parsed `HelpDocument` (no WebView).
public struct HelpMarkView: View {
    let document: HelpDocument
    let onNavigate: (String, String?) -> Void

    public init(document: HelpDocument, onNavigate: @escaping (String, String?) -> Void) {
        self.document = document
        self.onNavigate = onNavigate
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            if !document.title.isEmpty {
                VStack(alignment: .leading, spacing: DS.Space.xs) {
                    Text(document.title)
                        .font(DS.Fonts.welcomeTitle)
                        .foregroundStyle(DS.label)
                    if !document.summary.isEmpty {
                        Text(document.summary)
                            .font(DS.Fonts.body)
                            .foregroundStyle(DS.secondaryLabel)
                    }
                }
                Divider()
            }

            ForEach(Array(document.blocks.enumerated()), id: \.offset) { _, block in
                blockView(block)
            }
        }
        .frame(maxWidth: 680, alignment: .leading)
    }

    @ViewBuilder
    private func blockView(_ block: HelpBlock) -> some View {
        switch block {
        case .heading(let level, let text, let anchor):
            Text(text)
                .font(level == 1 ? DS.Fonts.welcomeTitle : (level == 2 ? DS.Fonts.reading.weight(.semibold) : DS.Fonts.bodySemibold))
                .foregroundStyle(DS.label)
                .padding(.top, level == 2 ? DS.Space.m : DS.Space.xs)
                .id(anchor)

        case .paragraph(let inlines):
            inlineFlow(inlines)

        case .bulletList(let items):
            VStack(alignment: .leading, spacing: DS.Space.xs) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .top, spacing: DS.Space.s) {
                        Text("•")
                            .font(DS.Fonts.reading)
                            .foregroundStyle(DS.secondaryLabel)
                        inlineFlow(item)
                    }
                }
            }

        case .numberedList(let items):
            VStack(alignment: .leading, spacing: DS.Space.xs) {
                ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                    HStack(alignment: .top, spacing: DS.Space.s) {
                        Text("\(idx + 1).")
                            .font(DS.Fonts.reading.monospacedDigit())
                            .foregroundStyle(DS.secondaryLabel)
                            .frame(minWidth: DS.Space.xl, alignment: .trailing)
                        inlineFlow(item)
                    }
                }
            }

        case .codeBlock(let code):
            Text(code)
                .font(DS.Fonts.code)
                .foregroundStyle(DS.label)
                .textSelection(.enabled)
                .padding(DS.Space.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: DS.Radius.control)
                        .fill(DS.controlBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.control)
                        .stroke(DS.separator, lineWidth: DS.Size.hairline)
                )

        case .image(let alt, let name):
            if let img = loadHandbookImage(named: name) {
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: 560)
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.control))
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.Radius.control)
                            .stroke(DS.separator, lineWidth: DS.Size.hairline)
                    )
                    .accessibilityLabel(alt)
            } else {
                Text(alt)
                    .font(DS.Fonts.control)
                    .foregroundStyle(DS.secondaryLabel)
            }

        case .table(let headers, let rows):
            VStack(spacing: 0) {
                tableRow(headers, isHeader: true)
                Divider()
                ForEach(Array(rows.enumerated()), id: \.offset) { rIdx, row in
                    tableRow(row, isHeader: false)
                    if rIdx + 1 < rows.count { Divider() }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.control)
                    .stroke(DS.separator, lineWidth: DS.Size.hairline)
            )
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.control))

        case .callout(let kind, let inlines):
            HStack(alignment: .top, spacing: DS.Space.m) {
                Rectangle()
                    .fill(DS.accent)
                    .frame(width: 3)
                VStack(alignment: .leading, spacing: DS.Space.xs) {
                    Text(kind)
                        .font(DS.Fonts.section)
                        .foregroundStyle(DS.accent)
                    inlineFlow(inlines)
                }
                .padding(.vertical, DS.Space.s)
                .padding(.trailing, DS.Space.m)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DS.controlBackground)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.control))
        }
    }

    private func tableRow(_ cells: [[HelpInline]], isHeader: Bool) -> some View {
        HStack(alignment: .top, spacing: DS.Space.m) {
            ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
                attributedInlineText(cell, font: isHeader ? DS.Fonts.section : DS.Fonts.control)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, DS.Space.m)
        .padding(.vertical, DS.Space.s)
        .background(isHeader ? DS.controlBackground : Color.clear)
    }

    @ViewBuilder
    private func inlineFlow(_ inlines: [HelpInline]) -> some View {
        let actionLinks = inlines.compactMap { item -> (String, HelpLinkTarget)? in
            if case .link(let label, let target) = item {
                switch target {
                case .sample, .tutorial, .command: return (label, target)
                default: return nil
                }
            }
            return nil
        }
        let nonAction = inlines.filter { item in
            if case .link(_, let target) = item {
                switch target {
                case .sample, .tutorial, .command: return false
                default: return true
                }
            }
            return true
        }

        VStack(alignment: .leading, spacing: DS.Space.s) {
            if !nonAction.isEmpty {
                attributedInlineText(nonAction, font: DS.Fonts.reading)
                    .textSelection(.enabled)
                    .environment(\.openURL, OpenURLAction { url in
                        if url.scheme == "davis-page" {
                            let page = url.host ?? ""
                            let anchor = url.fragment
                            if !page.isEmpty { onNavigate(page, anchor) }
                            return .handled
                        }
                        return .systemAction
                    })
            }
            if !actionLinks.isEmpty {
                HStack(spacing: DS.Space.s) {
                    ForEach(Array(actionLinks.enumerated()), id: \.offset) { _, pair in
                        Button(pair.0) { runAction(pair.1) }
                            .controlSize(.small)
                            .buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    private func attributedInlineText(_ inlines: [HelpInline], font: Font) -> Text {
        var combined = AttributedString()
        for item in inlines {
            switch item {
            case .text(let s):
                combined.append(AttributedString(s))
            case .bold(let s):
                var part = AttributedString(s)
                part.inlinePresentationIntent = .stronglyEmphasized
                combined.append(part)
            case .italic(let s):
                var part = AttributedString(s)
                part.inlinePresentationIntent = .emphasized
                combined.append(part)
            case .code(let s):
                var part = AttributedString(s)
                part.inlinePresentationIntent = .code
                combined.append(part)
            case .link(let label, let target):
                var part = AttributedString(label)
                if case .page(let id, let anchor) = target {
                    let suffix = anchor.map { "#\($0)" } ?? ""
                    part.link = URL(string: "davis-page://\(id)\(suffix)")
                } else if case .external(let raw) = target {
                    part.link = URL(string: raw)
                }
                combined.append(part)
            }
        }
        return Text(combined)
            .font(font)
            .foregroundStyle(DS.label)
    }

    private func runAction(_ target: HelpLinkTarget) {
        switch target {
        case .sample(let id):
            LaunchCoordinator.shared.openSample(id: id)
        case .tutorial(let id):
            LaunchCoordinator.shared.startTutorial(id: id)
        case .command(let id):
            if let ctx = CommandRunner.contextProvider() {
                CommandRegistry.run(id, registry: .standard, context: ctx)
            } else {
                let fallback = CommandContext(
                    project: ProjectModel(), workspace: WorkspaceModel(), window: nil)
                CommandRegistry.run(id, registry: .standard, context: fallback)
            }
        case .page(let id, let anchor):
            onNavigate(id, anchor)
        case .external:
            break
        }
    }

    private func loadHandbookImage(named name: String) -> NSImage? {
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        let url =
            Resources.bundle.url(forResource: base, withExtension: ext, subdirectory: "Handbook/images")
            ?? Resources.bundle.url(
                forResource: base, withExtension: ext, subdirectory: "Resources/Handbook/images")
        return url.flatMap { NSImage(contentsOf: $0) }
    }
}

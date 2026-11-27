import SwiftUI

/// Inline Find & Replace bar docked at the top of `TableEditorView` and `NoteEditorView`.
public struct FindReplaceBar: View {
    @Binding var query: String
    @Binding var replacement: String
    @Binding var matchCase: Bool
    @Binding var showReplace: Bool
    let matchCount: Int
    let currentIndex: Int
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onReplace: () -> Void
    let onReplaceAll: () -> Void
    let onClose: () -> Void

    public init(
        query: Binding<String>,
        replacement: Binding<String>,
        matchCase: Binding<Bool>,
        showReplace: Binding<Bool>,
        matchCount: Int,
        currentIndex: Int,
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onReplace: @escaping () -> Void,
        onReplaceAll: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        _query = query
        _replacement = replacement
        _matchCase = matchCase
        _showReplace = showReplace
        self.matchCount = matchCount
        self.currentIndex = currentIndex
        self.onPrevious = onPrevious
        self.onNext = onNext
        self.onReplace = onReplace
        self.onReplaceAll = onReplaceAll
        self.onClose = onClose
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            HStack(spacing: DS.Space.s) {
                Button {
                    showReplace.toggle()
                } label: {
                    Image(systemName: showReplace ? "chevron.down" : "chevron.right")
                        .font(DS.Fonts.control)
                        .foregroundStyle(DS.secondaryLabel)
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(.plain)
                .help(String(localized: "Toggle Replace"))

                HStack(spacing: DS.Space.xs) {
                    Image(systemName: "magnifyingglass")
                        .font(DS.Fonts.control)
                        .foregroundStyle(DS.tertiaryLabel)
                    TextField(String(localized: "Find"), text: $query)
                        .textFieldStyle(.plain)
                        .font(DS.Fonts.control)
                        .onSubmit { onNext() }
                }
                .padding(.horizontal, DS.Space.s)
                .padding(.vertical, DS.Space.xs)
                .frame(width: 220)
                .background(DS.textBackground)
                .overlay {
                    RoundedRectangle(cornerRadius: DS.Radius.control)
                        .stroke(DS.separator, lineWidth: 1)
                }
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.control))

                Text(statusLabel)
                    .font(DS.Fonts.status)
                    .foregroundStyle(DS.secondaryLabel)
                    .monospacedDigit()
                    .frame(minWidth: 72, alignment: .leading)

                HStack(spacing: 2) {
                    Button(action: onPrevious) {
                        Image(systemName: "chevron.up")
                            .font(DS.Fonts.control)
                    }
                    .controlSize(.small)
                    .disabled(matchCount == 0)
                    .help(String(localized: "Previous Match"))

                    Button(action: onNext) {
                        Image(systemName: "chevron.down")
                            .font(DS.Fonts.control)
                    }
                    .controlSize(.small)
                    .disabled(matchCount == 0)
                    .help(String(localized: "Next Match"))
                }

                Toggle(String(localized: "Aa"), isOn: $matchCase)
                    .toggleStyle(.button)
                    .controlSize(.small)
                    .help(String(localized: "Match Case"))

                Spacer()

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(DS.Fonts.control)
                        .foregroundStyle(DS.secondaryLabel)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .help(String(localized: "Close Find Bar"))
            }

            if showReplace {
                HStack(spacing: DS.Space.s) {
                    Spacer().frame(width: 16)
                    TextField(String(localized: "Replace with"), text: $replacement)
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                        .frame(width: 220)
                        .onSubmit { onReplace() }

                    Button(String(localized: "Replace"), action: onReplace)
                        .controlSize(.small)
                        .disabled(matchCount == 0)

                    Button(String(localized: "Replace All"), action: onReplaceAll)
                        .controlSize(.small)
                        .disabled(matchCount == 0)

                    Spacer()
                }
            }
        }
        .padding(.horizontal, DS.Space.l)
        .padding(.vertical, DS.Space.s)
        .background(DS.controlBackground)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DS.separator).frame(height: 1)
        }
    }

    private var statusLabel: String {
        if query.isEmpty { return "" }
        if matchCount == 0 { return String(localized: "No matches") }
        return String(localized: "\(currentIndex + 1) of \(matchCount)")
    }
}

import AppKit
import DavisCore
import SwiftUI

/// Plain-text note editor backed by `NSTextView` with Find & Replace
/// and body font (UI §11).
public struct NoteEditorView: View {
    let noteID: UUID
    let workspace: WorkspaceModel?
    let project: ProjectModel

    @State private var findQuery = ""
    @State private var replaceText = ""
    @State private var matchCase = false
    @State private var showReplace = false
    @State private var matchIndex = 0
    @State private var highlightedRange: NSRange?

    public init(
        noteID: UUID,
        workspace: WorkspaceModel? = nil,
        project: ProjectModel
    ) {
        self.noteID = noteID
        self.workspace = workspace
        self.project = project
    }

    public var body: some View {
        let _ = project.revision
        let text = project.state.notes[noteID]?.text ?? ""
        let findVisible = workspace?.findBarVisible ?? false
        let matches = findVisible
            ? FindReplaceEngine.findInNote(text, query: findQuery, matchCase: matchCase)
            : []
        VStack(spacing: 0) {
            if findVisible {
                FindReplaceBar(
                    query: $findQuery,
                    replacement: $replaceText,
                    matchCase: $matchCase,
                    showReplace: $showReplace,
                    matchCount: matches.count,
                    currentIndex: matches.isEmpty ? 0 : min(matchIndex, matches.count - 1),
                    onPrevious: { stepMatch(-1, in: matches) },
                    onNext: { stepMatch(1, in: matches) },
                    onReplace: { replaceCurrent(in: text, matches: matches) },
                    onReplaceAll: { replaceAll(in: text) },
                    onClose: {
                        workspace?.findBarVisible = false
                        highlightedRange = nil
                    })
            }
            NoteTextView(
                text: text,
                revision: project.revision,
                highlightedRange: highlightedRange
            ) { updated in
                let id = noteID
                _ = project.perform(
                    String(localized: "Edit Note"),
                    coalesce: "note.edit.\(id)"
                ) { state in
                    try state.setNoteText(note: id, text: updated)
                }
            }
        }
        .onChange(of: findQuery) {
            matchIndex = 0
            let next = FindReplaceEngine.findInNote(
                project.state.notes[noteID]?.text ?? "",
                query: findQuery, matchCase: matchCase)
            highlightedRange = next.first?.range
        }
        .onChange(of: matchCase) {
            matchIndex = 0
            let next = FindReplaceEngine.findInNote(
                project.state.notes[noteID]?.text ?? "",
                query: findQuery, matchCase: matchCase)
            highlightedRange = next.first?.range
        }
        .background(DS.textBackground)
    }

    private func stepMatch(_ delta: Int, in matches: [NoteMatch]) {
        guard !matches.isEmpty else {
            highlightedRange = nil
            return
        }
        matchIndex = (matchIndex + delta + matches.count) % matches.count
        highlightedRange = matches[matchIndex].range
    }

    private func replaceCurrent(in text: String, matches: [NoteMatch]) {
        guard !matches.isEmpty else { return }
        let idx = max(0, min(matchIndex, matches.count - 1))
        let updated = FindReplaceEngine.replaceInNote(
            text, match: matches[idx], replacement: replaceText)
        let id = noteID
        _ = project.perform(String(localized: "Replace")) { state in
            try state.setNoteText(note: id, text: updated)
        }
        let next = FindReplaceEngine.findInNote(
            updated, query: findQuery, matchCase: matchCase)
        if next.isEmpty {
            matchIndex = 0
            highlightedRange = nil
        } else {
            matchIndex = idx % next.count
            highlightedRange = next[matchIndex].range
        }
    }

    private func replaceAll(in text: String) {
        let result = FindReplaceEngine.replaceAllInNote(
            text, query: findQuery, replacement: replaceText, matchCase: matchCase)
        guard result.count > 0 else { return }
        let id = noteID
        _ = project.perform(String(localized: "Replace All")) { state in
            try state.setNoteText(note: id, text: result.text)
        }
        matchIndex = 0
        highlightedRange = nil
    }
}

private struct NoteTextView: NSViewRepresentable {
    let text: String
    let revision: Int
    let highlightedRange: NSRange?
    let onChange: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange) }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = .textBackgroundColor

        let textView = NSTextView()
        textView.isRichText = false
        textView.isEditable = true
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.font = DS.NSFonts.body
        textView.textColor = DS.NSColors.label
        textView.backgroundColor = .textBackgroundColor
        textView.drawsBackground = true
        textView.textContainerInset = NSSize(width: DS.Space.l, height: DS.Space.l)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.delegate = context.coordinator
        textView.string = text

        scrollView.documentView = textView
        context.coordinator.textView = textView
        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        context.coordinator.onChange = onChange
        guard let textView = context.coordinator.textView else { return }
        if textView.string != text && !context.coordinator.isEditing {
            let selection = textView.selectedRanges
            textView.string = text
            let maxLocation = (text as NSString).length
            let clamped = selection.map { value -> NSValue in
                let r = value.rangeValue
                let loc = min(r.location, maxLocation)
                let len = min(r.length, maxLocation - loc)
                return NSValue(range: NSRange(location: loc, length: len))
            }
            textView.selectedRanges = clamped
        }
        if let range = highlightedRange,
            range.location != NSNotFound,
            range.location + range.length <= (textView.string as NSString).length,
            context.coordinator.lastHighlightedRange != range
        {
            context.coordinator.lastHighlightedRange = range
            textView.setSelectedRange(range)
            textView.scrollRangeToVisible(range)
        } else if highlightedRange == nil {
            context.coordinator.lastHighlightedRange = nil
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        weak var textView: NSTextView?
        var onChange: (String) -> Void
        var isEditing = false
        var lastHighlightedRange: NSRange?

        init(onChange: @escaping (String) -> Void) {
            self.onChange = onChange
        }

        func textDidChange(_ notification: Notification) {
            guard let textView else { return }
            isEditing = true
            onChange(textView.string)
            isEditing = false
        }
    }
}

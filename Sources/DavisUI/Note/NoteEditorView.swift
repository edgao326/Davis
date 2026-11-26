import AppKit
import DavisCore
import SwiftUI

/// Plain-text note editor backed by `NSTextView` with the system find bar
/// and body font (UI §11).
public struct NoteEditorView: View {
    let noteID: UUID
    let project: ProjectModel

    public init(noteID: UUID, project: ProjectModel) {
        self.noteID = noteID
        self.project = project
    }

    public var body: some View {
        let _ = project.revision
        let text = project.state.notes[noteID]?.text ?? ""
        NoteTextView(text: text, revision: project.revision) { updated in
            let id = noteID
            _ = project.perform(
                String(localized: "Edit Note"),
                coalesce: "note.edit.\(id)"
            ) { state in
                try state.setNoteText(note: id, text: updated)
            }
        }
        .background(DS.textBackground)
    }
}

private struct NoteTextView: NSViewRepresentable {
    let text: String
    let revision: Int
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
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        weak var textView: NSTextView?
        var onChange: (String) -> Void
        var isEditing = false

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

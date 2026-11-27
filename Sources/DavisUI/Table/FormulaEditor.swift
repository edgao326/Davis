import AppKit
import DavisCore
import DavisFormula
import SwiftUI

/// The inspector's Formula section (UI §7): the monospaced editor with its
/// validity line, the `ƒ` function-browser button, column chips that insert
/// `col("name")`, and "Remove formula" (keeps values as plain data).
struct FormulaSection: View {
    let tableID: UUID
    let columns: [Int]
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

    /// The first selected column the formula edits.
    private var columnIndex: Int? {
        if let focus = workspace.formulaFocus { return focus }
        return columns.first
    }

    var body: some View {
        if let index = columnIndex {
            InspectorRow(label: String(localized: "Expression"), alignment: .top) {
                FormulaEditor(
                    tableID: tableID, column: index,
                    workspace: workspace, project: project)
            }
        } else {
            Text(String(localized: "Select a column to edit its formula."))
                .font(DS.Fonts.control)
                .foregroundStyle(DS.secondaryLabel)
        }
    }
}

/// One column's formula editor (applies as you type, coalesced).
struct FormulaEditor: View {
    let tableID: UUID
    let column: Int
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

    @State private var text = ""
    @State private var error: FormulaError?
    @State private var browserOpen = false
    @State private var loading = false

    private var table: DavisCore.Table? { project.state.tables[tableID] }
    private var columnID: UUID? { table?.columns[safe: column]?.id }

    /// The column's `columnFormula` derivation, if it has one.
    private var derivation: Derivation? {
        project.state.derivations.values.first {
            if case .columnFormula(let s) = $0.spec {
                return s.column == columnID
            }
            return false
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            HStack(alignment: .top, spacing: DS.Space.xs) {
                FormulaField(text: $text, errorRange: error?.range)
                    .frame(height: editorHeight)
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.Radius.control)
                            .stroke(DS.separator, lineWidth: 1))
                Button {
                    browserOpen.toggle()
                } label: {
                    Text("ƒ").font(DS.Fonts.dataHeader)
                }
                .buttonStyle(.plain)
                .help(String(localized: "Function browser"))
                .popover(isPresented: $browserOpen) {
                    FunctionBrowser { snippet in
                        insert(snippet)
                    }
                }
            }
            if workspace.showFunctionBrowser {
                FunctionBrowser { snippet in
                    insert(snippet)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.control)
                        .stroke(DS.separator, lineWidth: 1))
            }
            Text(error?.message ?? " ")
                .font(DS.Fonts.dataMeta)
                .foregroundStyle(error == nil ? DS.tertiaryLabel : DS.systemRed)
                .lineLimit(2)
            chips
            if derivation != nil {
                Button(String(localized: "Remove Formula")) {
                    remove()
                }
                .controlSize(.small)
            }
        }
        .onAppear { load() }
        .onChange(of: workspace.formulaFocus) { load() }
        .onChange(of: text) {
            if !loading { apply() }
        }
    }

    /// 3–8 lines growing with the text (UI §7).
    private var editorHeight: CGFloat {
        let charactersPerLine = 30
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
            .reduce(0) { $0 + max(1, ($1.count + charactersPerLine - 1) / charactersPerLine) }
        return CGFloat(min(8, max(3, lines))) * 17 + DS.Space.s
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: DS.Space.xs) {
                ForEach(table?.columns ?? [], id: \.id) { column in
                    Button {
                        insert("col(\"\(column.name)\")")
                    } label: {
                        Text(column.name)
                            .font(DS.Fonts.dataMeta)
                            .padding(.horizontal, DS.Space.s)
                            .padding(.vertical, DS.Space.xxs)
                            .background(DS.controlBackground)
                            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.control))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// The stored expression (or empty) whenever the focus column changes;
    /// also validates so a failed formula shows its message immediately.
    private func load() {
        loading = true
        defer { loading = false }
        text =
            derivation.map {
                if case .columnFormula(let s) = $0.spec { return s.expression }
                return ""
            } ?? ""
        error = nil
        if !text.trimmingCharacters(in: .whitespaces).isEmpty {
            do {
                _ = try Formula(text)
            } catch let formulaError as FormulaError {
                error = formulaError
            } catch {}
        }
    }

    private func insert(_ snippet: String) {
        text += snippet
    }

    /// Valid formulas are applied coalesced; invalid ones only show their
    /// message (with the error range underlined inside the editor).
    private func apply() {
        error = nil
        guard let columnID, table != nil else { return }
        if text.trimmingCharacters(in: .whitespaces).isEmpty {
            if let existing = derivation {
                _ = project.perform(String(localized: "Remove Formula")) { state in
                    try state.removeDerivation(existing.id, keepOutputs: true)
                }
            }
            return
        }
        do {
            _ = try Formula(text)
        } catch let formulaError as FormulaError {
            error = formulaError
            return
        } catch {
            return
        }
        _ = project.perform(
            String(localized: "Edit Formula"), coalesce: "formula.\(column)"
        ) { state in
            if let existing = derivation {
                try state.updateDerivation(
                    existing.id,
                    spec: .columnFormula(
                        ColumnFormulaSpec(
                            table: tableID, column: columnID,
                            expression: text)))
            } else {
                _ = try state.addDerivation(
                    name: "Column formula",
                    spec: .columnFormula(
                        ColumnFormulaSpec(
                            table: tableID, column: columnID,
                            expression: text)))
            }
        }
    }

    /// "Remove formula" keeps the current values as plain data (brief M4).
    private func remove() {
        guard let existing = derivation else { return }
        _ = project.perform(String(localized: "Remove Formula")) { state in
            try state.removeDerivation(existing.id, keepOutputs: true)
        }
        text = ""
        error = nil
    }
}

/// The monospaced field; the `FormulaError` range is underlined in red.
struct FormulaField: NSViewRepresentable {
    @Binding var text: String
    var errorRange: Range<Int>?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .noBorder
        let textView = NSTextView()
        textView.font = DS.NSFonts.formula
        textView.delegate = context.coordinator
        textView.isRichText = true
        textView.allowsUndo = true
        scrollView.documentView = textView
        return scrollView
    }

    /// Always accepts the proposed width — an NSScrollView's fitting size
    /// would otherwise push the ƒ button out of the inspector.
    func sizeThatFits(
        _ proposal: ProposedViewSize, nsView: NSScrollView, context: Context
    ) -> CGSize? {
        CGSize(
            width: proposal.width ?? 160,
            height: proposal.height ?? 60)
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else {
            return
        }
        if textView.string != text {
            textView.string = text
        }
        style(textView)
    }

    /// Clears any previous underline and underlines the error range.
    private func style(_ textView: NSTextView) {
        let storage = textView.textStorage
        let whole = NSRange(location: 0, length: storage?.length ?? 0)
        storage?.removeAttribute(.underlineStyle, range: whole)
        storage?.removeAttribute(.underlineColor, range: whole)
        if let range = errorRange, let storage {
            let start = min(range.lowerBound, storage.length)
            let end = min(range.upperBound, storage.length)
            if end > start {
                storage.addAttributes(
                    [
                        .underlineStyle: NSUnderlineStyle.single.rawValue,
                        .underlineColor: DS.NSColors.accent,
                    ],
                    range: NSRange(location: start, length: end - start))
            }
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        let parent: FormulaField

        init(_ parent: FormulaField) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else {
                return
            }
            parent.text = textView.string
            parent.style(textView)
        }
    }
}

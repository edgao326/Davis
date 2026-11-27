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
            FormulaEditor(
                tableID: tableID, column: index,
                workspace: workspace, project: project)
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
    @State private var editError: String?
    @State private var browserOpen = false
    @State private var editor = FormulaEditing()

    private static let commonFunctions = ["sin", "cos", "exp", "log", "ln", "sqrt", "abs", "pow"]

    private var table: DavisCore.Table? { project.state.tables[tableID] }
    private var columnID: UUID? { table?.columns[safe: column]?.id }

    var chipColumns: [Column] {
        _ = project.revision
        return table?.columns ?? []
    }

    /// The column's `columnFormula` derivation, if it has one.
    private var derivation: Derivation? {
        project.state.derivations.values.first {
            if case .columnFormula(let s) = $0.spec {
                return s.column == columnID
            }
            return false
        }
    }

    private var storedExpression: String? {
        guard case .columnFormula(let spec) = derivation?.spec else { return nil }
        return spec.expression
    }

    private var message: String? {
        if let error { return error.message }
        if let editError { return editError }
        if text == storedExpression, case .failed(let message) = derivation?.status {
            return message
        }
        return nil
    }

    var body: some View {
        let columns = chipColumns
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            InspectorRow(label: String(localized: "Expression"), alignment: .top) {
                VStack(alignment: .leading, spacing: DS.Space.xs) {
                    FormulaField(
                        text: Binding(get: { text }, set: { text = $0; apply() }),
                        errorRange: error?.range, editor: editor)
                    .frame(height: editorHeight)
                    .overlay {
                        RoundedRectangle(cornerRadius: DS.Radius.control)
                            .stroke(DS.separator, lineWidth: DS.Size.hairline)
                            .allowsHitTesting(false)
                    }
                    .overlay(alignment: .topLeading) {
                        if text.isEmpty {
                            Text(String(localized: "e.g., 2*col(A) + 1"))
                                .font(DS.Fonts.code)
                                .foregroundStyle(DS.tertiaryLabel)
                                .padding(DS.Space.xs)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    if let message {
                        Text(message)
                            .font(DS.Fonts.dataMeta)
                            .foregroundStyle(DS.systemRed)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            InspectorRow(label: String(localized: "Columns")) {
                chips(columns)
            }
            InspectorRow(label: String(localized: "Functions")) {
                Menu(String(localized: "Insert Function")) {
                    ForEach(Self.commonFunctions, id: \.self) { name in
                        Button(name) { editor.insert("\(name)()", enterParentheses: true) }
                    }
                    Divider()
                    Button(String(localized: "Browse All…")) { browserOpen = true }
                }
                .popover(isPresented: $browserOpen) {
                    FunctionBrowser(insert: insertFunction)
                }
            }
            if workspace.showFunctionBrowser {
                FunctionBrowser(insert: insertFunction)
            }
            if derivation != nil {
                InspectorRow(label: "") {
                    Button(String(localized: "Remove Formula"), action: remove)
                }
            }
        }
        .onAppear { load() }
        .onChange(of: columnID) { load() }
        .onChange(of: storedExpression) { old, _ in
            if text == (old ?? "") { load() }
        }
    }

    /// 3–8 lines growing with the text (UI §7).
    private var editorHeight: CGFloat {
        let charactersPerLine = 20
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
            .reduce(0) { $0 + max(1, ($1.count + charactersPerLine - 1) / charactersPerLine) }
        return CGFloat(min(8, max(3, lines))) * DS.Size.formulaLine + DS.Space.s
    }

    private func chips(_ columns: [Column]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: DS.Space.xs) {
                ForEach(columns, id: \.id) { column in
                    Button {
                        let name = column.name.replacingOccurrences(of: "\"", with: "\"\"")
                        editor.insert("col(\"\(name)\")")
                    } label: {
                        Text(column.name)
                            .font(DS.Fonts.dataMeta)
                            .padding(.horizontal, DS.Space.s)
                            .padding(.vertical, DS.Space.xxs)
                            .background(DS.controlBackground)
                            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.control))
                    }
                    .buttonStyle(.plain)
                    .help(String(localized: "Insert column \(column.name)"))
                }
            }
        }
    }

    /// The stored expression (or empty) whenever the focus column changes;
    /// also validates so a failed formula shows its message immediately.
    private func load() {
        text = storedExpression ?? ""
        error = nil
        editError = nil
        if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            do {
                _ = try Formula(text)
            } catch let formulaError as FormulaError {
                error = formulaError
            } catch {
                editError = error.localizedDescription
            }
        }
    }

    private func insertFunction(_ snippet: String) {
        browserOpen = false
        editor.insert(snippet, enterParentheses: true)
    }

    /// Valid formulas are applied coalesced; invalid ones only show their
    /// message (with the error range underlined inside the editor).
    private func apply() {
        error = nil
        editError = nil
        guard let columnID, table != nil else { return }
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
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
            editError = error.localizedDescription
            return
        }
        let result = project.perform(
            String(localized: "Edit Formula"), coalesce: "formula.\(columnID)"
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
        if case .failure(let error) = result { editError = error.message }
    }

    /// "Remove formula" keeps the current values as plain data (brief M4).
    private func remove() {
        guard let existing = derivation else { return }
        _ = project.perform(String(localized: "Remove Formula")) { state in
            try state.removeDerivation(existing.id, keepOutputs: true)
        }
        text = ""
        error = nil
        editError = nil
    }
}

final class FormulaEditing {
    weak var textView: NSTextView?

    func insert(_ snippet: String, enterParentheses: Bool = false) {
        guard let textView else { return }
        let selection = textView.selectedRange()
        textView.window?.makeFirstResponder(textView)
        textView.insertText(snippet, replacementRange: selection)
        if enterParentheses {
            textView.setSelectedRange(NSRange(
                location: selection.location + snippet.utf16.count - 1, length: 0))
        }
    }
}

/// The monospaced field; the `FormulaError` range is underlined in red.
struct FormulaField: NSViewRepresentable {
    @Binding var text: String
    var errorRange: Range<Int>?
    var editor: FormulaEditing? = nil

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
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = .width
        textView.textContainer?.widthTracksTextView = true
        textView.textContainerInset = NSSize(width: 0, height: DS.Space.xs)
        textView.setAccessibilityLabel(String(localized: "Formula expression"))
        scrollView.documentView = textView
        editor?.textView = textView
        return scrollView
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize, nsView: NSScrollView, context: Context
    ) -> CGSize? {
        CGSize(
            width: proposal.width ?? DS.Size.inspectorLabel,
            height: proposal.height ?? DS.Size.formulaLine * 3)
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else {
            return
        }
        context.coordinator.parent = self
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
            let start = text.index(text.startIndex, offsetBy: min(range.lowerBound, text.count))
            let end = text.index(text.startIndex, offsetBy: min(range.upperBound, text.count))
            if end > start {
                storage.addAttributes(
                    [
                        .underlineStyle: NSUnderlineStyle.single.rawValue,
                        .underlineColor: DS.NSColors.systemRed,
                    ],
                    range: NSRange(start..<end, in: text))
            }
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: FormulaField

        init(_ parent: FormulaField) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else {
                return
            }
            parent.text = textView.string
        }
    }
}

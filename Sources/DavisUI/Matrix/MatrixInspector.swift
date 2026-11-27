import DavisCore
import DavisFormula
import SwiftUI

/// The matrix editor's Format tab (UI §10): Dimensions, Coordinates, Format,
/// Formula (`i`, `j`, `x`, `y`), and Operations.
public struct MatrixInspector: View {
    let matrixID: UUID
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

    public init(matrixID: UUID, workspace: WorkspaceModel, project: ProjectModel) {
        self.matrixID = matrixID
        self.workspace = workspace
        self.project = project
    }

    private var matrix: Matrix? { project.state.matrices[matrixID] }

    public var body: some View {
        let _ = project.revision
        if let matrix {
            InspectorSection(title: String(localized: "Dimensions")) {
                MatrixDimensionsSection(matrix: matrix, project: project)
            }
            InspectorSection(title: String(localized: "Coordinates")) {
                MatrixCoordinatesSection(matrix: matrix, project: project)
            }
            InspectorSection(title: String(localized: "Format")) {
                MatrixFormatSection(matrix: matrix, project: project)
            }
            InspectorSection(title: String(localized: "Formula")) {
                MatrixFormulaSection(matrixID: matrixID, project: project)
            }
            InspectorSection(title: String(localized: "Operations")) {
                MatrixOperationsSection(
                    matrix: matrix, workspace: workspace, project: project)
            }
        }
    }
}

private struct MatrixDimensionsSection: View {
    let matrix: Matrix
    let project: ProjectModel

    var body: some View {
        InspectorRow(label: String(localized: "Rows")) {
            Stepper(
                value: Binding(
                    get: { matrix.rows },
                    set: { setSize(rows: $0, columns: matrix.columns) }),
                in: 1...100_000
            ) {
                Text("\(matrix.rows)").font(DS.Fonts.control)
            }
        }
        InspectorRow(label: String(localized: "Columns")) {
            Stepper(
                value: Binding(
                    get: { matrix.columns },
                    set: { setSize(rows: matrix.rows, columns: $0) }),
                in: 1...10_000
            ) {
                Text("\(matrix.columns)").font(DS.Fonts.control)
            }
        }
    }

    private func setSize(rows: Int, columns: Int) {
        let id = matrix.id
        _ = project.perform(
            String(localized: "Resize Matrix"),
            coalesce: "matrix.size.\(id)"
        ) { try $0.setMatrixSize(matrix: id, rows: rows, columns: columns) }
    }
}

private struct MatrixCoordinatesSection: View {
    let matrix: Matrix
    let project: ProjectModel

    @State private var xFrom = ""
    @State private var xTo = ""
    @State private var yFrom = ""
    @State private var yTo = ""

    var body: some View {
        InspectorRow(label: String(localized: "x from")) {
            TextField("1", text: $xFrom)
                .textFieldStyle(.roundedBorder)
                .onSubmit { apply() }
        }
        InspectorRow(label: String(localized: "x to")) {
            TextField("\(matrix.columns)", text: $xTo)
                .textFieldStyle(.roundedBorder)
                .onSubmit { apply() }
        }
        InspectorRow(label: String(localized: "y from")) {
            TextField("1", text: $yFrom)
                .textFieldStyle(.roundedBorder)
                .onSubmit { apply() }
        }
        InspectorRow(label: String(localized: "y to")) {
            TextField("\(matrix.rows)", text: $yTo)
                .textFieldStyle(.roundedBorder)
                .onSubmit { apply() }
        }
        .onAppear { sync() }
        .onChange(of: matrix.xFrom) { sync() }
        .onChange(of: matrix.xTo) { sync() }
        .onChange(of: matrix.yFrom) { sync() }
        .onChange(of: matrix.yTo) { sync() }
    }

    private func sync() {
        let fmt: ColumnFormat = .automatic(significant: 6)
        xFrom = CellFormatter.editable(matrix.xFrom, format: fmt)
        xTo = CellFormatter.editable(matrix.xTo, format: fmt)
        yFrom = CellFormatter.editable(matrix.yFrom, format: fmt)
        yTo = CellFormatter.editable(matrix.yTo, format: fmt)
    }

    private func apply() {
        guard let xf = Double(xFrom), let xt = Double(xTo),
            let yf = Double(yFrom), let yt = Double(yTo),
            xf < xt, yf < yt
        else { return }
        let id = matrix.id
        _ = project.perform(String(localized: "Set Coordinates")) {
            try $0.setMatrixCoordinates(matrix: id, xFrom: xf, xTo: xt, yFrom: yf, yTo: yt)
        }
    }
}

private struct MatrixFormatSection: View {
    let matrix: Matrix
    let project: ProjectModel

    var body: some View {
        InspectorRow(label: String(localized: "Format")) {
            Picker(
                String(localized: "Format"),
                selection: Binding(
                    get: { formatKind },
                    set: { setFormatKind($0) })
            ) {
                Text(String(localized: "Automatic")).tag("automatic")
                Text(String(localized: "Decimal")).tag("decimal")
                Text(String(localized: "Scientific")).tag("scientific")
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
        InspectorRow(label: String(localized: "Digits")) {
            Stepper(
                value: Binding(
                    get: { digits },
                    set: { setDigits($0) }),
                in: 1...15
            ) {
                Text("\(digits)").font(DS.Fonts.control)
            }
        }
    }

    private var formatKind: String {
        switch matrix.format {
        case .automatic: return "automatic"
        case .decimal: return "decimal"
        case .scientific: return "scientific"
        default: return "automatic"
        }
    }

    private var digits: Int {
        switch matrix.format {
        case .automatic(let n), .decimal(let n), .scientific(let n): return n
        default: return 6
        }
    }

    private func setFormatKind(_ kind: String) {
        let format: ColumnFormat
        switch kind {
        case "decimal": format = .decimal(places: min(digits, 12))
        case "scientific": format = .scientific(places: min(digits, 12))
        default: format = .automatic(significant: digits)
        }
        let id = matrix.id
        _ = project.perform(String(localized: "Change Format")) {
            try $0.setMatrixFormat(matrix: id, format: format)
        }
    }

    private func setDigits(_ n: Int) {
        let format: ColumnFormat
        switch matrix.format {
        case .decimal: format = .decimal(places: n)
        case .scientific: format = .scientific(places: n)
        default: format = .automatic(significant: n)
        }
        let id = matrix.id
        _ = project.perform(String(localized: "Change Format"), coalesce: "matrix.fmt.\(id)") {
            try $0.setMatrixFormat(matrix: id, format: format)
        }
    }
}

private struct MatrixFormulaSection: View {
    let matrixID: UUID
    let project: ProjectModel

    @State private var text = ""
    @State private var error: FormulaError?
    @State private var browserOpen = false
    @State private var loading = false

    private var derivation: Derivation? {
        project.state.derivations.values.first {
            if case .matrixFormula(let s) = $0.spec { return s.matrix == matrixID }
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
                            .stroke(DS.separator, lineWidth: DS.Size.hairline))
                Button {
                    browserOpen.toggle()
                } label: {
                    Text("ƒ").font(DS.Fonts.dataHeader)
                }
                .buttonStyle(.plain)
                .help(String(localized: "Function browser"))
                .popover(isPresented: $browserOpen) {
                    FunctionBrowser { insert($0) }
                }
            }
            Text(error?.message ?? " ")
                .font(DS.Fonts.dataMeta)
                .foregroundStyle(error == nil ? DS.tertiaryLabel : DS.systemRed)
                .lineLimit(2)
            HStack(spacing: DS.Space.xs) {
                ForEach(["i", "j", "x", "y"], id: \.self) { symbol in
                    Button {
                        insert(symbol)
                    } label: {
                        Text(symbol)
                            .font(DS.Fonts.dataMeta)
                            .padding(.horizontal, DS.Space.s)
                            .padding(.vertical, DS.Space.xxs)
                            .background(DS.controlBackground)
                            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.control))
                    }
                    .buttonStyle(.plain)
                }
            }
            if derivation != nil {
                Button(String(localized: "Remove Formula")) {
                    remove()
                }
                .controlSize(.small)
            }
        }
        .onAppear { load() }
        .onChange(of: text) {
            if !loading { apply() }
        }
    }

    private var editorHeight: CGFloat {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).count
        return CGFloat(min(6, max(3, lines))) * 17 + DS.Space.s
    }

    private func load() {
        loading = true
        defer { loading = false }
        if let d = derivation, case .matrixFormula(let s) = d.spec {
            text = s.expression
        } else {
            text = project.state.matrices[matrixID]?.formula ?? ""
        }
    }

    private func insert(_ snippet: String) {
        text += snippet
    }

    private func apply() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            error = nil
            return
        }
        do {
            _ = try Formula(trimmed)
            error = nil
        } catch let formulaError as FormulaError {
            error = formulaError
            return
        } catch {
            return
        }
        let id = matrixID
        let spec = DerivationSpec.matrixFormula(
            MatrixFormulaSpec(matrix: id, expression: trimmed))
        _ = project.perform(
            String(localized: "Edit Matrix Formula"),
            coalesce: "matrix.formula.\(id)"
        ) { state in
            if let existing = derivation {
                try state.updateDerivation(existing.id, spec: spec)
            } else {
                let name = state.matrices[id]?.name ?? "Matrix"
                try state.addDerivation(name: "\(name) formula", spec: spec)
            }
        }
    }

    private func remove() {
        guard let existing = derivation else { return }
        _ = project.perform(String(localized: "Remove Formula")) { state in
            try state.removeDerivation(existing.id, keepOutputs: true)
            state.matrices[matrixID]?.formula = nil
        }
        loading = true
        text = ""
        error = nil
        loading = false
    }
}

private struct MatrixOperationsSection: View {
    let matrix: Matrix
    let workspace: WorkspaceModel
    let project: ProjectModel

    private var isSquare: Bool { matrix.rows == matrix.columns }

    var body: some View {
        let adapter = MatrixGridAdapter(
            matrixID: matrix.id, project: project, workspace: workspace)
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            HStack(spacing: DS.Space.xs) {
                Button(String(localized: "Transpose")) { adapter.transpose() }
                Button(String(localized: "Invert")) { adapter.invert() }
                    .disabled(!isSquare)
            }
            HStack(spacing: DS.Space.xs) {
                Button(String(localized: "Mirror Horizontally")) { adapter.mirrorHorizontally() }
            }
            Button(String(localized: "Mirror Vertically")) { adapter.mirrorVertically() }
            HStack(spacing: DS.Space.xs) {
                Button(String(localized: "Determinant")) { adapter.determinant() }
                    .disabled(!isSquare)
                Button(String(localized: "Convert to Table")) { adapter.convertToTable() }
            }
        }
        .controlSize(.small)
    }
}

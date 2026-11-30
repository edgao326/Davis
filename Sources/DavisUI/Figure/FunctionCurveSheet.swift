import DavisCore
import DavisPlot
import SwiftUI

extension View {
    func functionCurvePresentation(_ context: CommandContext) -> some View {
        sheet(isPresented: Binding(
            get: { context.workspace.functionCurvePresented },
            set: { context.workspace.functionCurvePresented = $0 }
        )) {
            FunctionCurveSheet(title: String(localized: "Plot Function"), action: String(localized: "Create")) {
                label, source in
                var created: UUID?
                let result = context.project.perform(String(localized: "Plot Function")) { state in
                    let id = try state.addFigure(name: String(localized: "Function Plot"))
                    guard let layer = state.figures[id]?.layers.first else { return }
                    let series = PlotFactory.functionSeries(source, label: label, index: 0, theme: .modern)
                    try state.addSeries(figure: id, layer: layer.id, series: series)
                    created = id
                }
                guard case .success = result, let created else { return false }
                context.workspace.open(.figure(created), state: context.state)
                return true
            }
        }
    }
}

struct FunctionCurveDraft {
    enum Kind: String, CaseIterable { case cartesian, parametric, polar }

    var kind: Kind = .cartesian
    var cartesian = "sin(x)"
    var x = "cos(t)"
    var y = "sin(t)"
    var radius = "t"
    var theta = ""
    var from = "0"
    var to = "6.283185307179586"
    var points = "200"

    init(_ source: FunctionSource? = nil) {
        switch source {
        case .none: break
        case .cartesian(let expression, let lo, let hi, let count):
            kind = .cartesian
            cartesian = expression
            (from, to, points) = (String(lo), String(hi), String(count))
        case .parametric(let x, let y, let lo, let hi, let count):
            kind = .parametric
            (self.x, self.y) = (x, y)
            (from, to, points) = (String(lo), String(hi), String(count))
        case .polar(let r, let theta, let lo, let hi, let count):
            kind = .polar
            (radius, self.theta) = (r, theta)
            (from, to, points) = (String(lo), String(hi), String(count))
        }
    }

    func source() throws -> FunctionSource {
        guard let lo = Double(from.trimmingCharacters(in: .whitespaces)),
            let hi = Double(to.trimmingCharacters(in: .whitespaces)),
            let count = Int(points.trimmingCharacters(in: .whitespaces)) else {
            throw EditError("Enter numeric range limits and a whole number of samples.")
        }
        let source: FunctionSource
        switch kind {
        case .cartesian: source = .cartesian(expression: cartesian, from: lo, to: hi, points: count)
        case .parametric: source = .parametric(x: x, y: y, from: lo, to: hi, points: count)
        case .polar: source = .polar(r: radius, theta: theta, from: lo, to: hi, points: count)
        }
        try FunctionSampler.validate(source)
        return source
    }
}

struct FunctionCurveSheet: View {
    let title: String
    let action: String
    let onSave: (String, FunctionSource) -> Bool
    @Environment(\.dismiss) private var dismiss
    @State private var label: String
    @State private var draft: FunctionCurveDraft
    @State private var errorMessage = ""

    init(title: String, action: String, series: Series? = nil, onSave: @escaping (String, FunctionSource) -> Bool) {
        self.title = title
        self.action = action
        self.onSave = onSave
        let source: FunctionSource?
        if case .function(let function) = series?.source { source = function } else { source = nil }
        _draft = State(initialValue: FunctionCurveDraft(source))
        _label = State(initialValue: series?.label ?? String(localized: "Function"))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            Text(title).font(DS.Fonts.bodySemibold)
            Form {
                TextField(String(localized: "Label"), text: $label)
                Picker(String(localized: "Type"), selection: $draft.kind) {
                    Text(String(localized: "Cartesian")).tag(FunctionCurveDraft.Kind.cartesian)
                    Text(String(localized: "Parametric")).tag(FunctionCurveDraft.Kind.parametric)
                    Text(String(localized: "Polar")).tag(FunctionCurveDraft.Kind.polar)
                }
                switch draft.kind {
                case .cartesian:
                    expressionField("y(x)", text: $draft.cartesian)
                case .parametric:
                    expressionField("x(t)", text: $draft.x)
                    expressionField("y(t)", text: $draft.y)
                case .polar:
                    expressionField("r(t)", text: $draft.radius)
                    TextField("θ(t)", text: $draft.theta, prompt: Text(String(localized: "t (radians)")))
                        .font(DS.Fonts.code)
                }
                TextField(String(localized: "From"), text: $draft.from)
                TextField(String(localized: "To"), text: $draft.to)
                TextField(String(localized: "Samples"), text: $draft.points)
            }
            .controlSize(.small)
            if !errorMessage.isEmpty {
                Text(errorMessage).font(DS.Fonts.dataMeta).foregroundStyle(DS.systemRed)
            }
            HStack {
                Spacer()
                Button(String(localized: "Cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(action) { save() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(DS.Space.xl)
        .frame(width: DS.Size.paletteWidth)
    }

    private func expressionField(_ title: String, text: Binding<String>) -> some View {
        TextField(title, text: text).font(DS.Fonts.code)
    }

    private func save() {
        do {
            let source = try draft.source()
            if onSave(label, source) { dismiss() }
        } catch {
            errorMessage = (error as? EditError)?.message ?? error.localizedDescription
        }
    }
}

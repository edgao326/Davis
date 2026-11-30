import DavisCore
import DavisPlot
import SwiftUI

// MARK: - Axes Scope

struct FigureAxesInspectorSection: View {
    let figureID: UUID
    let figure: Figure
    let project: ProjectModel
    @Bindable var workspace: WorkspaceModel
    @Binding var selectedEdge: AxisPosition

    private var activeLayer: Layer? {
        let sel = CanvasSelection(element: workspace.figureSelection)
        if let lid = sel.layerID, let found = figure.layers.first(where: { $0.id == lid }) {
            return found
        }
        return figure.layers.first
    }

    private func axis(in layer: Layer) -> DavisCore.Axis {
        switch selectedEdge {
        case .bottom: return layer.bottom
        case .left: return layer.left
        case .top: return layer.top
        case .right: return layer.right
        }
    }

    private func editAxis(_ title: String, coalesce: String? = nil, _ body: (inout DavisCore.Axis) -> Void) {
        guard let lid = activeLayer?.id else { return }
        let edge = selectedEdge
        _ = project.perform(title, coalesce: coalesce) { state in
            try state.updateAxis(figure: figureID, layer: lid, edge: edge, body)
        }
    }

    var body: some View {
        if let layer = activeLayer {
            let ax = axis(in: layer)
            FigureInspectorGroup(title: String(localized: "Axis")) {
                Picker("", selection: $selectedEdge) {
                    Text(String(localized: "Bottom")).tag(AxisPosition.bottom)
                    Text(String(localized: "Left")).tag(AxisPosition.left)
                    Text(String(localized: "Top")).tag(AxisPosition.top)
                    Text(String(localized: "Right")).tag(AxisPosition.right)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)

                Toggle(
                    String(localized: "Show axis"),
                    isOn: Binding(
                        get: { ax.visible },
                        set: { v in editAxis(String(localized: "Toggle Axis")) { $0.visible = v } }))
                    .controlSize(.small)

                LabeledRow(String(localized: "Title")) {
                    TextField(
                        "",
                        text: Binding(
                            get: { ax.title },
                            set: { t in editAxis(String(localized: "Edit Axis Title"), coalesce: "ax-title") { $0.title = t } }))
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                }

                LabeledRow(String(localized: "Scale")) {
                    Picker(
                        "",
                        selection: Binding(
                            get: { ax.scale },
                            set: { sc in editAxis(String(localized: "Change Axis Scale")) { $0.scale = sc } })
                    ) {
                        Text(String(localized: "Linear")).tag(AxisScale.linear)
                        Text(String(localized: "Log10")).tag(AxisScale.log10)
                    }
                    .labelsHidden()
                    .controlSize(.small)
                }

                Toggle(
                    String(localized: "Automatic range"),
                    isOn: Binding(
                        get: { ax.autoRange },
                        set: { v in editAxis(String(localized: "Toggle Auto Range")) { $0.autoRange = v } }))
                    .controlSize(.small)

                if !ax.autoRange {
                    LabeledRow(String(localized: "Range")) {
                        HStack(spacing: DS.Space.xs) {
                            TextField(
                                "Min",
                                value: Binding(
                                    get: { ax.min },
                                    set: { v in editAxis(String(localized: "Change Axis Range"), coalesce: "ax-min") { $0.min = v } }),
                                format: .number)
                                .textFieldStyle(.roundedBorder)
                                .controlSize(.small)
                            Text("–").foregroundStyle(DS.secondaryLabel)
                            TextField(
                                "Max",
                                value: Binding(
                                    get: { ax.max },
                                    set: { v in editAxis(String(localized: "Change Axis Range"), coalesce: "ax-max") { $0.max = v } }),
                                format: .number)
                                .textFieldStyle(.roundedBorder)
                                .controlSize(.small)
                        }
                    }
                }

                Toggle(
                    String(localized: "Inverted"),
                    isOn: Binding(
                        get: { ax.inverted },
                        set: { v in editAxis(String(localized: "Invert Axis")) { $0.inverted = v } }))
                    .controlSize(.small)
            }

            AxisTickInspector(axis: ax, project: project, figureID: figureID, layerID: layer.id, edge: selectedEdge)
                .id("\(layer.id)-\(selectedEdge.rawValue)")
            FigureInspectorGroup(title: String(localized: "Grid")) {
                Toggle(
                    String(localized: "Major gridlines"),
                    isOn: Binding(
                        get: { ax.majorGrid?.visible ?? false },
                        set: { v in
                            editAxis(String(localized: "Toggle Grid")) {
                                var g = $0.majorGrid ?? LineStyle(visible: v, color: RGBA(0.85, 0.85, 0.85, 1), width: 0.5)
                                g.visible = v
                                $0.majorGrid = g
                            }
                        }))
                    .controlSize(.small)
                Toggle(
                    String(localized: "Minor gridlines"),
                    isOn: Binding(
                        get: { ax.minorGrid?.visible ?? false },
                        set: { v in
                            editAxis(String(localized: "Toggle Minor Grid")) {
                                var g = $0.minorGrid ?? LineStyle(visible: v, color: RGBA(0.92, 0.92, 0.92, 1), width: 0.5)
                                g.visible = v
                                $0.minorGrid = g
                            }
                        }))
                    .controlSize(.small)
            }
        }
    }
}

// MARK: - Series Scope

struct FigureSeriesInspectorSection: View {
    let figureID: UUID
    let figure: Figure
    let project: ProjectModel
    @Bindable var workspace: WorkspaceModel

    private var activeSeriesPair: (Layer, Series)? {
        switch workspace.figureSelection {
        case .series(let lid, let sid), .point(let lid, let sid, _), .colorBar(let lid, let sid):
            if let l = figure.layers.first(where: { $0.id == lid }),
                let s = l.series.first(where: { $0.id == sid })
            {
                return (l, s)
            }
        default:
            break
        }
        if let l = figure.layers.first, let s = l.series.first {
            return (l, s)
        }
        return nil
    }

    func editSeries(_ title: String, coalesce: String? = nil, _ body: (inout Series) -> Void) {
        guard let (_, series) = activeSeriesPair else { return }
        _ = project.perform(title, coalesce: coalesce) { state in
            try state.updateSeries(figure: figureID, series: series.id, body)
        }
    }

    var body: some View {
        if let (layer, series) = activeSeriesPair {
            FigureInspectorGroup(title: String(localized: "Series")) {
                LabeledRow(String(localized: "Label")) {
                    TextField(
                        "",
                        text: Binding(
                            get: { series.label },
                            set: { txt in editSeries(String(localized: "Rename Series"), coalesce: "s-label") { $0.label = txt } }))
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                }

                Toggle(
                    String(localized: "Visible"),
                    isOn: Binding(
                        get: { series.visible },
                        set: { v in editSeries(String(localized: "Toggle Series")) { $0.visible = v } }))
                    .controlSize(.small)
            }

            seriesAxisSettings(layer: layer, series: series)
            histogramSettings(for: series)
            FigureInspectorGroup(title: String(localized: "Line")) {
                Toggle(
                    String(localized: "Show line"),
                    isOn: Binding(
                        get: { series.style.line.visible },
                        set: { v in editSeries(String(localized: "Toggle Line")) { $0.style.line.visible = v } }))
                    .controlSize(.small)

                LabeledRow(String(localized: "Width")) {
                    Stepper(
                        String(format: "%.2g pt", series.style.line.width),
                        value: Binding(
                            get: { series.style.line.width },
                            set: { w in editSeries(String(localized: "Change Line Width"), coalesce: "s-lw") { $0.style.line.width = w } }),
                        in: 0.25...8, step: 0.25)
                        .controlSize(.small)
                }

                LabeledRow(String(localized: "Dash")) {
                    Picker(
                        "",
                        selection: Binding(
                            get: { series.style.line.dash },
                            set: { d in editSeries(String(localized: "Change Line Dash")) { $0.style.line.dash = d } })
                    ) {
                        Text(String(localized: "Solid")).tag(DashStyle.solid)
                        Text(String(localized: "Dashed")).tag(DashStyle.dashed)
                        Text(String(localized: "Dotted")).tag(DashStyle.dotted)
                        Text(String(localized: "Dash-dot")).tag(DashStyle.dashDot)
                    }
                    .labelsHidden()
                    .controlSize(.small)
                }
            }

            FigureInspectorGroup(title: String(localized: "Symbol")) {
                Toggle(
                    String(localized: "Show symbols"),
                    isOn: Binding(
                        get: { series.style.symbol.visible },
                        set: { v in editSeries(String(localized: "Toggle Symbols")) { $0.style.symbol.visible = v } }))
                    .controlSize(.small)

                LabeledRow(String(localized: "Shape")) {
                    Picker(
                        "",
                        selection: Binding(
                            get: { series.style.symbol.shape },
                            set: { sh in editSeries(String(localized: "Change Symbol")) { $0.style.symbol.shape = sh } })
                    ) {
                        Text(String(localized: "None")).tag(SymbolShape.none)
                        Text(String(localized: "Circle")).tag(SymbolShape.circle)
                        Text(String(localized: "Square")).tag(SymbolShape.square)
                        Text(String(localized: "Triangle")).tag(SymbolShape.triangleUp)
                        Text(String(localized: "Diamond")).tag(SymbolShape.diamond)
                        Text(String(localized: "Plus")).tag(SymbolShape.plus)
                        Text(String(localized: "Cross")).tag(SymbolShape.cross)
                        Text(String(localized: "Down Triangle")).tag(SymbolShape.triangleDown)
                        Text(String(localized: "Left Triangle")).tag(SymbolShape.triangleLeft)
                        Text(String(localized: "Right Triangle")).tag(SymbolShape.triangleRight)
                        Text(String(localized: "Horizontal Line")).tag(SymbolShape.horizontalLine)
                        Text(String(localized: "Vertical Line")).tag(SymbolShape.verticalLine)
                        Text(String(localized: "Star Lines")).tag(SymbolShape.starLines)
                        Text(String(localized: "Star")).tag(SymbolShape.star)
                        Text(String(localized: "Hexagon")).tag(SymbolShape.hexagon)
                    }
                    .labelsHidden()
                    .controlSize(.small)
                }

                LabeledRow(String(localized: "Size")) {
                    Stepper(
                        String(format: "%.1f pt", series.style.symbol.size),
                        value: Binding(
                            get: { series.style.symbol.size },
                            set: { sz in editSeries(String(localized: "Change Symbol Size"), coalesce: "s-ssz") { $0.style.symbol.size = sz } }),
                        in: 2...16, step: 0.5)
                        .controlSize(.small)
                }
            }
        } else {
            Text(String(localized: "This figure has no series yet."))
                .font(DS.Fonts.status)
                .foregroundStyle(DS.secondaryLabel)
        }
    }
}

// MARK: - Text Scope

struct FigureTextInspectorSection: View {
    let figureID: UUID
    let figure: Figure
    let project: ProjectModel
    @Bindable var workspace: WorkspaceModel

    private static let symbols = [
        "\\alpha", "\\beta", "\\gamma", "\\delta", "\\epsilon", "\\lambda", "\\mu",
        "\\pi", "\\sigma", "\\tau", "\\omega", "\\Delta", "\\Sigma", "\\Omega",
        "±", "×", "°", "·", "∞",
    ]

    private var currentText: String {
        switch workspace.figureSelection {
        case .axisTitle(let lid, let pos):
            guard let l = figure.layers.first(where: { $0.id == lid }) else { return "" }
            switch pos {
            case .bottom: return l.bottom.title
            case .left: return l.left.title
            case .top: return l.top.title
            case .right: return l.right.title
            }
        case .layerTitle(let lid):
            return figure.layers.first(where: { $0.id == lid })?.title ?? ""
        case .annotation(let lid, let aid):
            if let l = figure.layers.first(where: { $0.id == lid }),
                case .text(let t) = l.annotations.first(where: { $0.id == aid })
            {
                return t.text
            }
            return ""
        default:
            return figure.layers.first?.bottom.title ?? ""
        }
    }

    private func setText(_ newText: String) {
        _ = project.perform(String(localized: "Edit Text"), coalesce: "txt-edit") { state in
            guard var f = state.figures[figureID] else { return }
            switch workspace.figureSelection {
            case .axisTitle(let lid, let pos):
                try state.updateAxis(figure: figureID, layer: lid, edge: pos) { $0.title = newText }
                return
            case .layerTitle(let lid):
                if let idx = f.layers.firstIndex(where: { $0.id == lid }) { f.layers[idx].title = newText }
            case .annotation(let lid, let aid):
                if let lIdx = f.layers.firstIndex(where: { $0.id == lid }),
                    let aIdx = f.layers[lIdx].annotations.firstIndex(where: { $0.id == aid }),
                    case .text(var t) = f.layers[lIdx].annotations[aIdx]
                {
                    t.text = newText
                    f.layers[lIdx].annotations[aIdx] = .text(t)
                }
            default:
                if !f.layers.isEmpty { f.layers[0].bottom.title = newText }
            }
            f.revision &+= 1
            state.figures[figureID] = f
        }
    }

    var body: some View {
        FigureInspectorGroup(title: String(localized: "Text")) {
            TextField(
                String(localized: "Label markup (e.g. x^{2}, \\alpha)"),
                text: Binding(get: { currentText }, set: { setText($0) }))
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)

            HStack(spacing: DS.Space.xs) {
                Button("x²") { setText(currentText + "^{}") }.controlSize(.small)
                Button("x₂") { setText(currentText + "_{}") }.controlSize(.small)
                Button("B") { setText(currentText + "**text**") }.bold().controlSize(.small)
                Button("I") { setText(currentText + "*text*") }.italic().controlSize(.small)
            }
        }

        FigureInspectorGroup(title: String(localized: "Symbols")) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 5), spacing: 4) {
                ForEach(Self.symbols, id: \.self) { sym in
                    Button(displayGlyph(sym)) {
                        setText(currentText + sym)
                    }
                    .controlSize(.small)
                }
            }
        }
    }

    private func displayGlyph(_ token: String) -> String {
        switch token {
        case "\\alpha": return "α"; case "\\beta": return "β"; case "\\gamma": return "γ"
        case "\\delta": return "δ"; case "\\epsilon": return "ε"; case "\\lambda": return "λ"
        case "\\mu": return "μ"; case "\\pi": return "π"; case "\\sigma": return "σ"
        case "\\tau": return "τ"; case "\\omega": return "ω"; case "\\Delta": return "Δ"
        case "\\Sigma": return "Σ"; case "\\Omega": return "Ω"
        default: return token
        }
    }
}

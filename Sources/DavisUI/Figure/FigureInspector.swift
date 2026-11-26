import DavisCore
import DavisPlot
import SwiftUI

/// Figure inspector **Format** tab with four scopes: Figure, Axes, Series, Text (UI §8.4, part-3 M6).
public struct FigureInspector: View {
    let figureID: UUID
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

    @State private var scopeOverride: FigureInspectorScope?
    @State private var selectedEdge: AxisPosition = .bottom

    public init(
        figureID: UUID, workspace: WorkspaceModel, project: ProjectModel,
        initialScope: FigureInspectorScope? = nil
    ) {
        self.figureID = figureID
        self.workspace = workspace
        self.project = project
        _scopeOverride = State(initialValue: initialScope)
    }

    private var activeScope: FigureInspectorScope {
        scopeOverride ?? CanvasSelection(element: workspace.figureSelection).scope
    }

    public var body: some View {
        let _ = project.revision
        if let figure = project.state.figures[figureID] {
            VStack(spacing: 0) {
                Picker(
                    String(localized: "Scope"),
                    selection: Binding(
                        get: { activeScope },
                        set: { scopeOverride = $0 })
                ) {
                    ForEach(FigureInspectorScope.allCases) { s in
                        Text(s.rawValue).tag(s)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
                .padding(.horizontal, DS.Space.m)
                .padding(.vertical, DS.Space.s)

                Divider()

                ScrollView {
                    VStack(alignment: .leading, spacing: DS.Space.l) {
                        switch activeScope {
                        case .figure:
                            figureScopeView(figure)
                        case .axes:
                            FigureAxesInspectorSection(
                                figureID: figureID, figure: figure,
                                project: project, workspace: workspace,
                                selectedEdge: $selectedEdge)
                        case .series:
                            FigureSeriesInspectorSection(
                                figureID: figureID, figure: figure,
                                project: project, workspace: workspace)
                        case .text:
                            FigureTextInspectorSection(
                                figureID: figureID, figure: figure,
                                project: project, workspace: workspace)
                        }
                    }
                    .padding(DS.Space.m)
                }
            }
            .onChange(of: workspace.figureSelection) {
                scopeOverride = nil
                switch workspace.figureSelection {
                case .axis(_, let pos), .axisTitle(_, let pos), .tickLabels(_, let pos), .grid(_, let pos):
                    selectedEdge = pos
                default:
                    break
                }
            }
        }
    }

    @ViewBuilder
    private func figureScopeView(_ figure: Figure) -> some View {
        // Size & Presets
        FigureInspectorGroup(title: String(localized: "Page")) {
            LabeledRow(String(localized: "Preset")) {
                Picker(
                    "",
                    selection: Binding(
                        get: { matchingPresetName(for: figure) },
                        set: { name in
                            guard let preset = FigureSizePreset.named(name) else { return }
                            _ = project.perform(String(localized: "Change Figure Size")) { state in
                                try state.setFigureSize(figure: figureID, preset: preset)
                            }
                        })
                ) {
                    Text(String(localized: "Custom")).tag("Custom")
                    ForEach(FigureSizePreset.builtins, id: \.name) { preset in
                        Text(preset.name).tag(preset.name)
                    }
                }
                .labelsHidden()
                .controlSize(.small)
            }

            LabeledRow(String(localized: "Size (pt)")) {
                HStack(spacing: DS.Space.xs) {
                    TextField(
                        "W",
                        value: Binding(
                            get: { figure.width },
                            set: { w in
                                _ = project.perform(String(localized: "Resize Figure"), coalesce: "fig-size") { s in
                                    guard var f = s.figures[figureID] else { return }
                                    f.width = max(72, w)
                                    f.revision &+= 1
                                    s.figures[figureID] = f
                                }
                            }),
                        format: .number.precision(.fractionLength(0...1)))
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                    Text("×").foregroundStyle(DS.secondaryLabel)
                    TextField(
                        "H",
                        value: Binding(
                            get: { figure.height },
                            set: { h in
                                _ = project.perform(String(localized: "Resize Figure"), coalesce: "fig-size") { s in
                                    guard var f = s.figures[figureID] else { return }
                                    f.height = max(72, h)
                                    f.revision &+= 1
                                    s.figures[figureID] = f
                                }
                            }),
                        format: .number.precision(.fractionLength(0...1)))
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                }
            }

            LabeledRow(String(localized: "Theme")) {
                Picker(
                    "",
                    selection: Binding(
                        get: { FigureTheme.builtins.first?.name ?? "Plain" },
                        set: { name in
                            guard let theme = FigureTheme.builtins.first(where: { $0.name == name }) else { return }
                            _ = project.perform(String(localized: "Apply Theme")) { state in
                                try state.applyTheme(figure: figureID, theme: theme)
                            }
                        })
                ) {
                    ForEach(FigureTheme.builtins, id: \.name) { theme in
                        Text(theme.name).tag(theme.name)
                    }
                }
                .labelsHidden()
                .controlSize(.small)
            }

            LabeledRow(String(localized: "Font")) {
                HStack(spacing: DS.Space.xs) {
                    TextField(
                        "",
                        text: Binding(
                            get: { figure.fontFamily },
                            set: { fam in
                                _ = project.perform(String(localized: "Change Font"), coalesce: "fig-font") { s in
                                    guard var f = s.figures[figureID] else { return }
                                    f.fontFamily = fam
                                    f.revision &+= 1
                                    s.figures[figureID] = f
                                }
                            }))
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                    Stepper(
                        "\(Int(figure.baseFontSize)) pt",
                        value: Binding(
                            get: { figure.baseFontSize },
                            set: { sz in
                                _ = project.perform(String(localized: "Change Font Size"), coalesce: "fig-fsize") { s in
                                    guard var f = s.figures[figureID] else { return }
                                    f.baseFontSize = max(6, min(36, sz))
                                    f.revision &+= 1
                                    s.figures[figureID] = f
                                }
                            }),
                        in: 6...36)
                        .controlSize(.small)
                }
            }
        }

        // Layers
        FigureInspectorGroup(title: String(localized: "Layers")) {
            HStack(spacing: DS.Space.xs) {
                Button(String(localized: "Add Layer")) {
                    _ = project.perform(String(localized: "Add Layer")) { state in
                        guard var f = state.figures[figureID] else { return }
                        f.layers.append(Layer(id: UUID()))
                        f.revision &+= 1
                        state.figures[figureID] = f
                    }
                }
                .controlSize(.small)

                Menu(String(localized: "Arrange")) {
                    ForEach(LayerArrangement.allCases) { preset in
                        Button(preset.rawValue) {
                            _ = project.perform(String(localized: "Arrange Layers")) { state in
                                guard var f = state.figures[figureID] else { return }
                                LayerArrange.apply(preset, to: &f)
                                state.figures[figureID] = f
                            }
                        }
                    }
                }
                .controlSize(.small)
            }

            ForEach(Array(figure.layers.enumerated()), id: \.element.id) { idx, layer in
                HStack {
                    Text(String(localized: "Layer \(idx + 1) · \(layer.series.count) series"))
                        .font(DS.Fonts.status)
                    Spacer()
                    if figure.layers.count > 1 {
                        Button {
                            _ = project.perform(String(localized: "Remove Layer")) { state in
                                guard var f = state.figures[figureID], f.layers.count > 1 else { return }
                                f.layers.removeAll { $0.id == layer.id }
                                f.revision &+= 1
                                state.figures[figureID] = f
                            }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func matchingPresetName(for figure: Figure) -> String {
        for preset in FigureSizePreset.builtins {
            if abs(preset.width - figure.width) < 1 && abs(preset.height - figure.height) < 1 {
                return preset.name
            }
        }
        return "Custom"
    }
}

struct FigureInspectorGroup<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.s) {
            Text(title)
                .font(DS.Fonts.section)
                .foregroundStyle(DS.secondaryLabel)
            content
        }
    }
}

struct LabeledRow<Content: View>: View {
    let label: String
    @ViewBuilder let content: Content

    init(_ label: String, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .center, spacing: DS.Space.s) {
            Text(label)
                .font(DS.Fonts.status)
                .foregroundStyle(DS.secondaryLabel)
                .frame(width: 72, alignment: .trailing)
            content
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

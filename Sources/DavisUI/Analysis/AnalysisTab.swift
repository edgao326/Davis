import DavisCore
import SwiftUI

/// The Analysis inspector tab (UI design §12, `docs/mockups/02-analysis.png`):
/// four blocks — Input, Model/Parameters, Output, Result — plus footer
/// (Update when data changes · Revert · Fit/Run).
public struct AnalysisTab: View {
    public let figureID: UUID?
    public let project: ProjectModel
    public let workspace: WorkspaceModel

    @State private var previewTask: Task<Void, Never>?

    public init(figureID: UUID?, project: ProjectModel, workspace: WorkspaceModel) {
        self.figureID = figureID
        self.project = project
        self.workspace = workspace
    }

    public var body: some View {
        let _ = project.revision
        if let draft = workspace.analysisDraft {
            analysisContent(draft)
        } else {
            emptyState
        }
    }

    private var emptyState: some View {
        let context = CommandContext(project: project, workspace: workspace, window: nil)
        let hasData = CommandDefinitions.resolveDataRange(context) != nil
        let quickItems: [(String, String)] = [
            ("analysis.quickFit.linear", String(localized: "Linear")),
            ("analysis.quickFit.poly", String(localized: "Polynomial")),
            ("analysis.quickFit.expDecay", String(localized: "Exponential Decay")),
            ("analysis.quickFit.expGrowth", String(localized: "Exponential Growth")),
            ("analysis.quickFit.boltzmann", String(localized: "Boltzmann (Sigmoidal)")),
            ("analysis.quickFit.gauss", String(localized: "Gaussian")),
            ("analysis.quickFit.lorentz", String(localized: "Lorentzian")),
            ("analysis.fit.multipeak", String(localized: "Multi-Peak Fit…")),
            ("analysis.fit.wizard", String(localized: "Fit Wizard…")),
        ]
        return ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.m) {
                Text(String(localized: "Quick Fit"))
                    .font(DS.Fonts.section)
                    .foregroundStyle(DS.label)
                Text(
                    hasData
                        ? String(localized: "Run a fit on the selected data, or use the Analysis menu.")
                        : String(localized: "Select a series or a Y column to run a fit.")
                )
                .font(DS.Fonts.status)
                .foregroundStyle(DS.secondaryLabel)

                VStack(alignment: .leading, spacing: DS.Space.xs) {
                    ForEach(quickItems, id: \.0) { id, label in
                        Button {
                            CommandRegistry.run(id, registry: .standard, context: context)
                        } label: {
                            Text(label)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .controlSize(.small)
                        .disabled(!hasData)
                    }
                }
                Spacer()
            }
            .padding(DS.Space.m)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func analysisContent(_ draft: AnalysisDraft) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.l) {
                    Text(draft.name)
                        .font(DS.Fonts.section)

                    inputBlock(draft)

                    FigureInspectorGroup(title: middleTitle(for: draft.spec)) {
                        AnalysisMiddleForm(
                            draft: draft, state: project.state,
                            onPickCentres: {
                                workspace.activeTool = .peakPicker
                            })
                    }

                    outputBlock(draft)

                    resultBlock(draft)
                }
                .padding(DS.Space.m)
            }

            Divider()

            footerBlock(draft)
        }
        .toggleStyle(.checkbox)
        .controlSize(.small)
        .onAppear {
            if draft.derivationID == nil {
                schedulePreview(draft)
            }
        }
        .onChange(of: draft.spec) { _, _ in
            schedulePreview(draft)
        }
    }

    private func middleTitle(for spec: DerivationSpec) -> String {
        if case .fit = spec { return String(localized: "Model") }
        return String(localized: "Parameters")
    }

    @ViewBuilder
    private func inputBlock(_ draft: AnalysisDraft) -> some View {
        FigureInspectorGroup(title: String(localized: "Input")) {
            if let names = statisticsInput(for: draft.spec) {
                LabeledRow(String(localized: "Columns")) {
                    Text(names).font(DS.Fonts.status)
                }
            } else {
                LabeledRow(String(localized: "Series")) {
                    Text(seriesSummary(for: draft.spec))
                        .font(DS.Fonts.status)
                        .lineLimit(1)
                }
            }

            if case .fit(let fit) = draft.spec {
                let hasRange = fit.input.xMin != nil || fit.input.xMax != nil
                LabeledRow(String(localized: "Range")) {
                    VStack(alignment: .leading, spacing: DS.Space.xs) {
                        Picker(
                            "",
                            selection: Binding(
                                get: { hasRange },
                                set: { useSelected in
                                    var updated = fit
                                    if useSelected {
                                        if let fid = figureID, let r = workspace.figureRanges[fid] {
                                            updated.input.xMin = r.minX
                                            updated.input.xMax = r.maxX
                                        } else {
                                            updated.input.xMin = 0
                                            updated.input.xMax = 10
                                        }
                                    } else {
                                        updated.input.xMin = nil
                                        updated.input.xMax = nil
                                    }
                                    draft.spec = .fit(updated)
                                })
                        ) {
                            Text(String(localized: "All")).tag(false)
                            Text(String(localized: "Selected range")).tag(true)
                        }
                        .pickerStyle(.radioGroup)
                        .labelsHidden()
                        .controlSize(.small)

                        if hasRange {
                            HStack(spacing: DS.Space.xs) {
                                Text(String(localized: "From"))
                                    .font(DS.Fonts.dataMeta)
                                    .foregroundStyle(DS.secondaryLabel)
                                TextField(
                                    "",
                                    value: Binding(
                                        get: { fit.input.xMin ?? 0 },
                                        set: { v in
                                            var u = fit
                                            u.input.xMin = v
                                            draft.spec = .fit(u)
                                        }),
                                    format: .number)
                                    .textFieldStyle(.roundedBorder)
                                    .controlSize(.small)
                                Text(String(localized: "To"))
                                    .font(DS.Fonts.dataMeta)
                                    .foregroundStyle(DS.secondaryLabel)
                                TextField(
                                    "",
                                    value: Binding(
                                        get: { fit.input.xMax ?? 10 },
                                        set: { v in
                                            var u = fit
                                            u.input.xMax = v
                                            draft.spec = .fit(u)
                                        }),
                                    format: .number)
                                    .textFieldStyle(.roundedBorder)
                                    .controlSize(.small)
                            }
                        }
                    }
                }

                LabeledRow(String(localized: "Weighting")) {
                    let wTag: Int = {
                        switch fit.weighting {
                        case .none: return 0
                        case .yError: return 1
                        case .poisson: return 2
                        case .column: return 0
                        }
                    }()
                    Picker(
                        "",
                        selection: Binding(
                            get: { wTag },
                            set: { tag in
                                var u = fit
                                u.weighting = tag == 1 ? .yError : (tag == 2 ? .poisson : .none)
                                draft.spec = .fit(u)
                            })
                    ) {
                        Text(String(localized: "None")).tag(0)
                        Text(String(localized: "Y error bars")).tag(1)
                        Text(String(localized: "Poisson")).tag(2)
                    }
                    .labelsHidden()
                    .controlSize(.small)
                }
            }
        }
    }

    @ViewBuilder
    private func outputBlock(_ draft: AnalysisDraft) -> some View {
        FigureInspectorGroup(title: String(localized: "Output")) {
            if case .fit(let fit) = draft.spec {
                let isUniform: Bool = {
                    if case .uniform = fit.curve { return true }
                    return false
                }()
                LabeledRow(String(localized: "Curve")) {
                    Picker(
                        "",
                        selection: Binding(
                            get: { isUniform },
                            set: { u in
                                var updated = fit
                                updated.curve = u ? .uniform(points: 100) : .sameX
                                draft.spec = .fit(updated)
                            })
                    ) {
                        Text(String(localized: "100 points")).tag(true)
                        Text(String(localized: "Same x as data")).tag(false)
                    }
                    .pickerStyle(.radioGroup)
                    .labelsHidden()
                    .controlSize(.small)
                }

                Toggle(
                    String(localized: "Add curve to figure"),
                    isOn: Binding(
                        get: { draft.addCurveToFigure },
                        set: { draft.addCurveToFigure = $0 }))
                    .controlSize(.small)

                Toggle(
                    String(localized: "Residuals column"),
                    isOn: Binding(
                        get: { fit.residuals },
                        set: { v in
                            var u = fit
                            u.residuals = v
                            draft.spec = .fit(u)
                        }))
                    .controlSize(.small)
            } else if statisticsInput(for: draft.spec) != nil {
                Text(String(localized: "Results table"))
                    .font(DS.Fonts.status)
                    .foregroundStyle(DS.secondaryLabel)
            } else {
                Toggle(
                    String(localized: "Add curve to figure"),
                    isOn: Binding(
                        get: { draft.addCurveToFigure },
                        set: { draft.addCurveToFigure = $0 }))
                    .controlSize(.small)
            }
        }
    }

    @ViewBuilder
    private func resultBlock(_ draft: AnalysisDraft) -> some View {
        let stored = draft.derivationID.flatMap { project.state.derivations[$0] }
        let committed = stored?.spec == draft.spec ? stored : nil
        let error: String? = {
            if case .failed(let message)? = committed?.status { return message }
            return committed == nil ? draft.lastError : nil
        }()
        FigureInspectorGroup(title: String(localized: "Result")) {
            if let err = error {
                Text(err)
                    .font(DS.Fonts.status)
                    .foregroundStyle(DS.systemRed)
            } else if let res = committed?.result ?? draft.lastResult {
                let statsText = res.statistics.sorted(by: { $0.key < $1.key }).map { stat in
                    "\(stat.key) \(String(format: "%.5g", stat.value).replacingOccurrences(of: "-", with: "\u{2212}"))"
                }.joined(separator: " · ")
                Text(statsText.isEmpty ? res.message : (res.message.isEmpty ? statsText : "\(statsText) · \(res.message)"))
                    .font(DS.Fonts.status)
                    .foregroundStyle(DS.label)
            } else {
                Text(String(localized: "Not run yet."))
                    .font(DS.Fonts.status)
                    .foregroundStyle(DS.secondaryLabel)
            }
        }
    }

    private func statisticsInput(for spec: DerivationSpec) -> String? {
        let (table, columns): (UUID, [UUID])
        switch spec {
        case .statistics(let stats): (table, columns) = (stats.table, stats.columns)
        case .frequencyCount(let stats): (table, columns) = (stats.table, [stats.column])
        default: return nil
        }
        let names = columns.compactMap { id in
            project.state.tables[table]?.columns.first { $0.id == id }?.name
        }
        return names.isEmpty ? String(localized: "Missing columns") : names.joined(separator: ", ")
    }

    private func footerBlock(_ draft: AnalysisDraft) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.s) {
            Toggle(
                String(localized: "Update when data changes"),
                isOn: Binding(
                    get: { draft.live },
                    set: { draft.live = $0 }))
                .controlSize(.small)

            HStack {
                Spacer()
                Button(String(localized: "Revert")) {
                    draft.revert(from: project.state)
                    workspace.analysisPreview = nil
                }
                .controlSize(.small)
                .disabled(draft.derivationID == nil)

                Button(primaryActionTitle(for: draft.spec)) {
                    draft.commit(into: project, workspace: workspace)
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(DS.Space.m)
    }

    private func primaryActionTitle(for spec: DerivationSpec) -> String {
        if case .fit = spec { return String(localized: "Fit") }
        return String(localized: "Run")
    }

    private func seriesSummary(for spec: DerivationSpec) -> String {
        let range: DataRange? = {
            switch spec {
            case .fit(let f): return f.input
            case .fftFilter(let f): return f.input
            case .smooth(let s): return s.input
            case .interpolate(let i): return i.input
            case .integrate(let i): return i.input
            case .differentiate(let d): return d.input
            default: return nil
            }
        }()
        if let r = range, let table = project.state.tables[r.table] {
            let yName = table.columns.first(where: { $0.id == r.y })?.name ?? "y"
            return "\(yName) (\(table.name))"
        }
        return String(localized: "Selected data")
    }

    private func schedulePreview(_ draft: AnalysisDraft) {
        previewTask?.cancel()
        previewTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled else { return }
            let preview = draft.computePreview(in: project.state)
            workspace.analysisPreview = preview
        }
    }
}

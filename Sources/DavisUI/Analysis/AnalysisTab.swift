import DavisCore
import SwiftUI

/// The Analysis inspector tab (UI design §12, `docs/mockups/02-analysis.png`):
/// four blocks — Input, Model/Parameters, Output, Result — plus footer
/// (Update when data changes · Revert · Fit/Run).
public struct AnalysisTab: View {
    public let figureID: UUID?
    public let project: ProjectModel
    public let workspace: WorkspaceModel
    @State private var resolvedStudyPreview: PreviewRequest?

    private struct PreviewRequest: Equatable {
        let spec: DerivationSpec
        let revision: Int
        let needed: Bool
    }

    public init(figureID: UUID?, project: ProjectModel, workspace: WorkspaceModel) {
        self.figureID = figureID
        self.project = project
        self.workspace = workspace
    }

    public var body: some View {
        let _ = project.revision
        VStack(spacing: 0) {
            if workspace.pendingAnalysisChange != nil {
                replacementPrompt
                Divider()
            }
            switch workspace.analysisPresentation {
            case .draft(let draft):
                analysisContent(draft).id(ObjectIdentifier(draft))
            case .result(let id):
                if project.state.derivations[id] != nil, let draft = workspace.analysisDraft {
                    analysisContent(draft).id(ObjectIdentifier(draft))
                } else {
                    Text(String(localized: "This analysis is no longer available."))
                        .font(DS.Fonts.status)
                        .padding(DS.Space.m)
                }
            case nil:
                emptyState
            }
        }
    }

    private var replacementPrompt: some View {
        VStack(alignment: .leading, spacing: DS.Space.s) {
            Text(String(localized: "Replace this draft? Unsaved changes will be discarded."))
                .font(DS.Fonts.body)
            HStack {
                Button(String(localized: "Keep Draft")) { workspace.finishAnalysisChange(replace: false) }
                Button(String(localized: "Replace Draft")) { workspace.finishAnalysisChange(replace: true) }
            }
            .controlSize(.small)
        }
        .padding(DS.Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        let context = CommandContext(project: project, workspace: workspace, window: nil)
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
                    CommandDefinitions.resolveDataRange(context) != nil
                        ? String(localized: "Run a fit on the selected data, or use the Analysis menu.")
                        : String(localized: "Select a series or a Y column to run a fit.")
                )
                .font(DS.Fonts.status)
                .foregroundStyle(DS.secondaryLabel)

                VStack(alignment: .leading, spacing: DS.Space.xs) {
                    ForEach(quickItems, id: \.0) { id, label in
                        let available = CommandRegistry.standard.command(id)?.isEnabled(context)
                        Button {
                            CommandRegistry.run(id, registry: .standard, context: context)
                        } label: {
                            Text(label)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .controlSize(.small)
                        .disabled(available?.isEnabled != true)
                    }
                }
                Spacer()
            }
            .padding(DS.Space.m)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func analysisContent(_ draft: AnalysisDraft) -> some View {
        let preview = PreviewRequest(
            spec: draft.spec, revision: project.revision,
            needed: draft.derivationID == nil || draft.isDirty)
        return VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.l) {
                    Text(draft.name)
                        .font(DS.Fonts.section)
                    if let error = analysisIssue(draft) {
                        Text(error)
                            .font(DS.Fonts.status)
                            .foregroundStyle(DS.systemRed)
                    }

                    if draft.spec.isStudy && draft.derivationID != nil {
                        resultBlock(draft)
                        DisclosureGroup(String(localized: "Setup")) {
                            VStack(alignment: .leading, spacing: DS.Space.l) {
                                setupBlocks(draft)
                            }.padding(.top, DS.Space.s)
                        }.font(DS.Fonts.control)
                    } else {
                        setupBlocks(draft)
                        outputBlock(draft)
                        resultBlock(draft)
                    }
                }
                .padding(DS.Space.m)
            }

            Divider()

            footerBlock(draft, studyPreviewPending: draft.spec.isStudy && preview.needed && resolvedStudyPreview != preview)
        }
        .toggleStyle(.checkbox)
        .controlSize(.small)
        .task(id: preview) { @MainActor in
            resolvedStudyPreview = nil
            workspace.analysisPreview = nil
            guard preview.needed else { return }
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled, workspace.analysisDraft === draft else { return }
            workspace.analysisPreview = draft.computePreview(in: project.state)
            if draft.spec.isStudy { resolvedStudyPreview = preview }
        }
    }

    @ViewBuilder
    private func setupBlocks(_ draft: AnalysisDraft) -> some View {
        inputBlock(draft)

        FigureInspectorGroup(title: middleTitle(for: draft.spec)) {
            if let form = CommandDefinitions.featureAnalysisForms.first(where: { $0.matches(draft.spec) }) {
                form.makeMethodView(draft, project.state)
            } else {
                AnalysisMiddleForm(
                    draft: draft, state: project.state,
                    onPickCentres: draft.targetFigureID == nil ? nil : {
                        if workspace.openAnalysisFigure(draft, state: project.state) {
                            workspace.activeTool = .peakPicker
                        }
                    })
            }
        }
    }

    private func analysisIssue(_ draft: AnalysisDraft) -> String? {
        if draft.derivationID == nil || draft.isDirty {
            guard !draft.spec.isStudy else { return nil }
            return workspace.analysisPreview?.errorMessage.map { String(localized: "Invalid preview: \($0)") }
        }
        guard let id = draft.derivationID, let stored = project.state.derivations[id],
            case .failed(let message) = stored.status
        else { return nil }
        if stored.result != nil {
            return String(localized: "Update failed: \(message) The previous result is out of date.")
        }
        return String(localized: "Update failed: \(message)")
    }

    private func middleTitle(for spec: DerivationSpec) -> String {
        if case .fit = spec { return String(localized: "Model") }
        if case .study = spec { return String(localized: "Method") }
        if spec.isSignalMethod { return String(localized: "Method") }
        return String(localized: "Parameters")
    }

    private func inputBlock(_ draft: AnalysisDraft) -> some View {
        FigureInspectorGroup(title: String(localized: "Input")) {
            AnalysisInputSummary(draft: draft, project: project, workspace: workspace)
            if case .fit(let fit) = draft.spec {
                AnalysisFitInput(draft: draft, fit: fit, table: project.state.tables[fit.input.table])
            }
        }
    }

    @ViewBuilder
    private func outputBlock(_ draft: AnalysisDraft) -> some View {
        if case .study = draft.spec {
            EmptyView()
        } else {
            tableOutputBlock(draft)
        }
    }

    private func tableOutputBlock(_ draft: AnalysisDraft) -> some View {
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
            } else if draft.spec.showsTableOutputOnly {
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
        FigureInspectorGroup(title: String(localized: "Result")) {
            if draft.derivationID == nil || draft.isDirty {
                if let preview = workspace.analysisPreview {
                    if let error = preview.errorMessage {
                        if draft.spec.isStudy {
                            Text(error).font(DS.Fonts.status).foregroundStyle(DS.label)
                            if let preflight = preview.studyPreflight, preflight.counts.total > 0,
                               preflight.counts.used + preflight.counts.excluded.values.reduce(0, +) == preflight.counts.total
                            {
                                StudyRowCounts(counts: preflight.counts)
                            }
                        }
                    } else {
                        resultValues(preview.result, heading: String(localized: "Preview"), spec: draft.spec)
                    }
                } else {
                    Text(String(localized: "Preparing preview…")).font(DS.Fonts.status)
                }
            } else if let stored {
                if case .failed = stored.status {
                    if let previous = stored.result {
                        resultValues(previous, heading: String(localized: "Previous result · stale"), spec: stored.spec)
                    }
                } else {
                    resultValues(stored.result, heading: project.state.analysisState(of: stored.id)?.label ?? "",
                        spec: stored.spec)
                    if stored.spec.isSignalMethod, let tableID = stored.output.tableID {
                        Button(String(localized: "Open Output Table")) {
                            workspace.open(.table(tableID), state: project.state)
                        }
                        .disabled(project.state.tables[tableID] == nil)
                    }
                }
                if let card = project.state.results.first(where: { $0.derivation == stored.id }) {
                    Button(String(localized: "Add to Notebook")) {
                        NotebookActions.add(.result(card.id), context: CommandContext(
                            project: project, workspace: workspace, window: nil))
                    }
                }
            }
        }
    }

    private func resultValues(_ result: AnalysisResult?, heading: String, spec: DerivationSpec) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            Text(heading).font(DS.Fonts.section)
            if let study = result?.study {
                StudyResultSummary(result: study)
            } else if let result, let diagnostics = result.fitDiagnostics {
                FitResultSummary(result: result, diagnostics: diagnostics)
            } else if let result, spec.isSignalMethod {
                Group { SignalResultSummary(result: result) }.font(DS.Fonts.status)
            } else if let result {
                let stats = result.statistics.sorted { $0.key < $1.key }.map {
                    "\($0.key) \(String(format: "%.5g", $0.value).replacingOccurrences(of: "-", with: "\u{2212}"))"
                }
                Text((stats + [result.message]).filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(DS.Fonts.status)
            } else {
                Text(String(localized: "Not run yet."))
                    .font(DS.Fonts.status)
                    .foregroundStyle(DS.secondaryLabel)
            }
        }
    }

    private func footerBlock(_ draft: AnalysisDraft, studyPreviewPending: Bool) -> some View {
        let frozen = draft.derivationID.flatMap { project.state.derivations[$0]?.frozen } == true
        return VStack(alignment: .leading, spacing: DS.Space.s) {
            Toggle(
                String(localized: "Update when data changes"),
                isOn: Binding(
                    get: { draft.live },
                    set: { draft.live = $0 }))
                .controlSize(.small)
                .disabled(frozen)

            HStack {
                Spacer()
                Button(String(localized: "Revert")) {
                    draft.revert(from: project.state)
                    workspace.analysisPreview = nil
                }
                .controlSize(.small)
                .disabled(draft.derivationID == nil)

                Button(primaryActionTitle(for: draft.spec)) {
                    if draft.commit(into: project, workspace: workspace) != nil {
                        workspace.presentAnalysis(draft)
                    }
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
                .disabled(
                    frozen || studyPreviewPending || workspace.analysisPreview?.errorMessage != nil || workspace.pendingAnalysisChange != nil
                        || ((draft.derivationID == nil || draft.isDirty) && workspace.analysisPreview == nil))
            }
        }
        .padding(DS.Space.m)
    }

    private func primaryActionTitle(for spec: DerivationSpec) -> String {
        if case .fit = spec { return String(localized: "Fit") }
        return String(localized: "Run")
    }

}

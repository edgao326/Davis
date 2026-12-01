import DavisCore
import Foundation
import SwiftUI

enum AnalysisPresentation {
    case draft(AnalysisDraft)
    case result(derivationID: UUID)
}

struct AnalysisFormRegistration {
    let matches: (DerivationSpec) -> Bool
    let makeMethodView: (AnalysisDraft, ProjectState) -> AnyView
}

struct AnalysisFigureOrigin: Equatable {
    let id: UUID
    let layer: UUID
    let series: UUID
}

extension WorkspaceModel {
    func requestAnalysisChange(_ change: @escaping (WorkspaceModel) -> Void) {
        inspectorVisible = true
        inspectorTab = "Analysis"
        if analysisDraft?.isDirty == true {
            pendingAnalysisChange = change
        } else {
            pendingAnalysisChange = nil
            change(self)
        }
    }

    func finishAnalysisChange(replace: Bool) {
        let pending = pendingAnalysisChange
        pendingAnalysisChange = nil
        if replace { pending?(self) }
    }

    func presentAnalysis(_ draft: AnalysisDraft) {
        analysisDraft = draft
        analysisPreview = nil
        if let id = draft.derivationID {
            analysisPresentation = .result(derivationID: id)
            analysisOrigins[id] = draft.figureOrigin
        } else {
            analysisPresentation = .draft(draft)
        }
        inspectorVisible = true
        inspectorTab = "Analysis"
    }

    func requestAnalysisResult(_ id: UUID, project: ProjectModel) {
        if analysisDraft?.derivationID == id {
            inspectorVisible = true
            inspectorTab = "Analysis"
            return
        }
        requestAnalysisChange { workspace in
            guard let derivation = project.state.derivations[id] else { return }
            let origin = workspace.analysisOrigins[id]
            let series = origin.flatMap { origin in
                project.state.figures[origin.id]?.layers.first(where: { $0.id == origin.layer })?
                    .series.first(where: { $0.id == origin.series })
            }
            workspace.presentAnalysis(AnalysisDraft(
                derivation: derivation, origin: origin, xAxis: series?.xAxis ?? .bottom,
                yAxis: series?.yAxis ?? .left))
        }
    }
}

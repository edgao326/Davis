import Foundation

extension DerivationEngine {
    static func runStudy(
        _ state: ProjectState, _ derivation: inout Derivation, _ spec: StudySpec
    ) throws -> StudySpec {
        let (preview, effectiveSpec) = state.evaluateStudy(spec, names: derivation.inputNames)
        guard let result = preview.result else {
            throw EditError(preview.error ?? preview.preflight.issues.first?.message ?? "The analysis did not run.")
        }
        let title = StudyRunnerRegistry.shared.descriptor(for: spec.method)?.title ?? derivation.name
        let names = inputColumns(of: derivation, in: state).map { $0.1 }
        let resultTitle = names.isEmpty ? title : "\(title) of \(names.joined(separator: ", "))"
        derivation.result = AnalysisResult(title: resultTitle, study: result)
        return effectiveSpec
    }
}

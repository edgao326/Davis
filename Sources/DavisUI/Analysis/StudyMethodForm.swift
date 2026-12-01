import DavisCore
import SwiftUI

struct StudyMethodForm: View {
    static let registration = AnalysisFormRegistration(
        matches: {
            if case .study = $0 { return true }
            return false
        },
        makeMethodView: { draft, _ in
            guard case .study(let spec) = draft.spec else { return AnyView(EmptyView()) }
            return AnyView(StudyMethodForm(spec: spec))
        })

    let spec: StudySpec

    var body: some View {
        Text(spec.question.prompt).font(DS.Fonts.status)
        if let descriptor = StudyRunnerRegistry.shared.descriptor(for: spec.method),
            descriptor.question == spec.question
        {
            LabeledRow(String(localized: "Method")) {
                Text(descriptor.title).font(DS.Fonts.status)
            }
            if !descriptor.whyText.isEmpty {
                Text(descriptor.whyText).font(DS.Fonts.status).foregroundStyle(DS.secondaryLabel)
            }
        } else {
            Text(String(localized: "This analysis method is unavailable."))
                .font(DS.Fonts.status)
                .foregroundStyle(DS.secondaryLabel)
        }
    }
}

struct StudyResultSummary: View {
    let result: StudyResult

    var body: some View {
        if let estimate = result.estimate {
            Text("\(estimate.label): \(estimate.value.formatted()) \(estimate.unit ?? "")")
                .font(DS.Fonts.status)
        }
        Text("\(result.counts.used) of \(result.counts.total) rows used")
            .font(DS.Fonts.status)
            .foregroundStyle(DS.secondaryLabel)
        ForEach(Array(result.warnings.enumerated()), id: \.offset) { _, warning in
            Text(warning.message).font(DS.Fonts.status).foregroundStyle(DS.secondaryLabel)
        }
    }
}

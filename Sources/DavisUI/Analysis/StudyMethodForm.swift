import DavisCore
import SwiftUI

struct StudyMethodForm: View {
    static let registration = AnalysisFormRegistration(
        matches: {
            if case .study = $0 { return true }
            return false
        },
        makeMethodView: { draft, state in
            guard case .study(let spec) = draft.spec else { return AnyView(EmptyView()) }
            return AnyView(StudyMethodForm(draft: draft, spec: spec, state: state))
        })

    let draft: AnalysisDraft
    let spec: StudySpec
    let state: ProjectState

    var body: some View {
        Text(spec.question.prompt).font(DS.Fonts.status)
        if let descriptor = StudyRunnerRegistry.shared.descriptor(for: spec.method),
            descriptor.question == spec.question
        {
            methodPicker(descriptor)
            if !descriptor.whyText.isEmpty {
                Text(descriptor.whyText).font(DS.Fonts.status).foregroundStyle(DS.secondaryLabel)
            }
            if let method = StatisticsStudyMethod(rawValue: spec.method.rawValue) {
                inputs(descriptor, method: method)
            }
        } else {
            Text(String(localized: "This analysis method is unavailable."))
                .font(DS.Fonts.status)
                .foregroundStyle(DS.secondaryLabel)
        }
    }

    private func methodPicker(_ descriptor: StudyMethodDescriptor) -> some View {
        let methods = StudyRunnerRegistry.shared.methods(for: spec.question)
        return LabeledRow(String(localized: "Method")) {
            if methods.count > 1 {
                Picker(String(localized: "Method"), selection: Binding(
                    get: { spec.method },
                    set: { method in
                        update {
                            $0.method = method
                            $0.input.roles = [:]
                            $0.settings = [:]
                        }
                    }
                )) {
                    ForEach(methods, id: \.id) { Text($0.title).tag($0.id) }
                }.labelsHidden()
            } else {
                Text(descriptor.title).font(DS.Fonts.status)
            }
        }
    }

    @ViewBuilder
    private func inputs(_ descriptor: StudyMethodDescriptor, method: StatisticsStudyMethod) -> some View {
        if let table = state.tables[spec.input.table] {
            ForEach(descriptor.roles, id: \.role) { requirement in
                rolePicker(requirement, columns: table.columns)
            }
        }
        if method == .welchT {
            let groups = state.studyGroupChoices(spec)
            ForEach(descriptor.settings.filter { isGroup($0.key) }, id: \.key) { setting in
                choicePicker(setting, choices: groups, placeholder: String(localized: "Choose Group"))
            }
        }
        if let reference = descriptor.settings.first(where: { $0.key == StatisticsStudyMethod.nullMean }) {
            numberField(reference)
        }
        if spec.input.scope != .all {
            Button(String(localized: "Use All Rows")) { update { $0.input.scope = .all } }
        }
        let rowPolicy = method == .pairedT ? "Rows with a masked or missing measurement are dropped as whole pairs."
            : "Rows with masked or missing inputs are omitted together."
        Text(rowPolicy).font(DS.Fonts.status).foregroundStyle(DS.secondaryLabel)
        DisclosureGroup(String(localized: "Assumptions")) {
            Text(method.assumptions)
                .font(DS.Fonts.status)
                .foregroundStyle(DS.secondaryLabel)
        }.font(DS.Fonts.control)
        let advanced = descriptor.settings.filter { $0.key == StatisticsStudyMethod.confidence || $0.key == StatisticsStudyMethod.tail }
        if !advanced.isEmpty {
            DisclosureGroup(String(localized: "Advanced")) {
                ForEach(advanced, id: \.key) { setting in
                    if let choices = setting.choices {
                        choicePicker(setting, choices: choices)
                    } else {
                        numberField(setting)
                    }
                }
            }.font(DS.Fonts.control)
        }
    }

    private func rolePicker(_ requirement: StudyRoleRequirement, columns: [Column]) -> some View {
        let occupied = Set(spec.input.roles.filter { $0.key != requirement.role }.map(\.value))
        let compatible = columns.filter {
            guard !occupied.contains($0.id) else { return false }
            if case .text = $0.values { return requirement.kind == .categorical }
            return true
        }
        let current = spec.input.roles[requirement.role]
        return LabeledRow(requirement.label) {
            Picker(requirement.label, selection: Binding(
                get: { spec.input.roles[requirement.role] },
                set: { column in
                    update {
                        $0.input.roles[requirement.role] = column
                        if requirement.role == .group {
                            $0.settings[StatisticsStudyMethod.firstGroup] = nil
                            $0.settings[StatisticsStudyMethod.secondGroup] = nil
                        }
                    }
                }
            )) {
                Text(String(localized: "Choose Column")).tag(nil as UUID?)
                ForEach(compatible, id: \.id) { Text($0.name).tag(Optional($0.id)) }
                if let current, !compatible.contains(where: { $0.id == current }) {
                    Text(String(localized: "Unavailable Column")).tag(Optional(current))
                }
            }.labelsHidden()
        }
    }

    private func choicePicker(_ setting: StudySettingDescriptor, choices: [String], placeholder: String? = nil) -> some View {
        let value = spec.settings[setting.key] ?? setting.default
        let selected: String
        if case .choice(let selection) = value { selected = selection } else { selected = "" }
        return LabeledRow(setting.label) {
            Picker(setting.label, selection: Binding(
                get: { selected }, set: { choice in update { $0.settings[setting.key] = .choice(choice) } }
            )) {
                if let placeholder { Text(placeholder).tag("") }
                ForEach(choices, id: \.self) { choice in
                    Text(setting.key == StatisticsStudyMethod.tail ? tailTitle(choice) : choice).tag(choice)
                }
                if !selected.isEmpty && !choices.contains(selected) {
                    Text(selected + " (unavailable)").tag(selected)
                }
            }.labelsHidden()
        }
    }

    private func numberField(_ setting: StudySettingDescriptor) -> some View {
        let percent = setting.key == StatisticsStudyMethod.confidence
        let value = spec.settings[setting.key] ?? setting.default
        let label = percent ? String(localized: "Confidence (%)") : setting.label
        let text: String
        switch value {
        case .number(let number): text = (percent ? number * 100 : number).formatted(.number.grouping(.never))
        case .choice(let invalid): text = invalid
        default: text = ""
        }
        return LabeledRow(label) {
            StudyNumericField(label: label, initial: text) { typed in
                let number = try? FloatingPointFormatStyle<Double>.number.parseStrategy.parse(typed)
                update { $0.settings[setting.key] = number.map { .number(percent ? $0 / 100 : $0) } ?? .choice(typed) }
            }.id(setting.key)
        }
    }

    private func isGroup(_ key: String) -> Bool {
        key == StatisticsStudyMethod.firstGroup || key == StatisticsStudyMethod.secondGroup
    }

    private func tailTitle(_ choice: String) -> String {
        switch choice {
        case "less": String(localized: "Less than null")
        case "greater": String(localized: "Greater than null")
        default: String(localized: "Two-sided")
        }
    }

    private func update(_ edit: (inout StudySpec) -> Void) {
        guard case .study(var current) = draft.spec else { return }
        edit(&current)
        draft.spec = .study(current)
    }
}

private struct StudyNumericField: View {
    let label: String
    let initial: String
    let onEdit: (String) -> Void
    @FocusState private var focused: Bool
    @State private var text = ""

    var body: some View {
        TextField(label, text: Binding(get: { focused ? text : initial }, set: {
            text = $0
            onEdit($0)
        }))
        .focused($focused)
        .onChange(of: focused) { if focused { text = initial } }
        .labelsHidden()
        .multilineTextAlignment(.trailing)
        .font(DS.Fonts.data)
        .frame(maxWidth: DS.Size.numericField)
    }
}

import SwiftUI

/// Collapsible 44 pt guide bar docked above the editor area during a tutorial
/// (docs/04-instruction-and-samples.md §3.2).
public struct GuideBar: View {
    @Bindable var runner: TutorialRunner
    let project: ProjectModel
    let workspace: WorkspaceModel
    let onClose: () -> Void

    public init(
        runner: TutorialRunner,
        project: ProjectModel,
        workspace: WorkspaceModel,
        onClose: @escaping () -> Void
    ) {
        self.runner = runner
        self.project = project
        self.workspace = workspace
        self.onClose = onClose
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            mainRow
                .frame(height: DS.Size.guideBar)
                .padding(.horizontal, DS.Space.l)

            if runner.showDetails, !runner.isComplete, let step = runner.currentStep {
                Divider()
                VStack(alignment: .leading, spacing: DS.Space.s) {
                    Text(step.instruction).foregroundStyle(DS.label)
                    Text(step.detail).foregroundStyle(DS.secondaryLabel)
                }
                .font(DS.Fonts.control)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, DS.Space.l)
                .padding(.vertical, DS.Space.m)
            }
            Divider()
        }
        .background(DS.controlBackground)
    }

    @ViewBuilder
    private var mainRow: some View {
        if runner.isComplete {
            HStack(spacing: DS.Space.m) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(DS.accent)
                Text(String(localized: "Tutorial complete: \(runner.tutorial.title)."))
                    .font(DS.Fonts.bodySemibold)
                    .foregroundStyle(DS.label)
                Spacer()
                Button(String(localized: "Done")) {
                    onClose()
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
            }
        } else if let step = runner.currentStep {
            HStack(spacing: DS.Space.m) {
                Text("\(runner.stepIndex + 1) / \(runner.stepCount)")
                    .font(DS.Fonts.status)
                    .foregroundStyle(DS.secondaryLabel)
                    .padding(.horizontal, DS.Space.s)
                    .padding(.vertical, DS.Space.xxs)
                    .background(
                        RoundedRectangle(cornerRadius: DS.Radius.control)
                            .fill(DS.windowBackground)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.Radius.control)
                            .stroke(DS.separator, lineWidth: DS.Size.hairline)
                    )

                Text(step.instruction)
                    .font(DS.Fonts.body)
                    .foregroundStyle(DS.label)
                    .lineLimit(2)

                Spacer(minLength: DS.Space.m)

                Button(runner.showDetails ? String(localized: "Hide Details") : String(localized: "Details")) {
                    runner.showDetails.toggle()
                }
                .controlSize(.small)
                .buttonStyle(.borderless)

                if step.perform != nil {
                    Button(String(localized: "Do It for Me")) {
                        runner.doItForMe(project: project, workspace: workspace)
                    }
                    .controlSize(.small)
                    .buttonStyle(.bordered)
                }

                if step.check.kind == "manual" {
                    Button(
                        runner.stepIndex + 1 == runner.stepCount
                            ? String(localized: "Finish")
                            : String(localized: "Next")
                    ) {
                        runner.next()
                    }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)
                }

                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(DS.Fonts.control)
                        .foregroundStyle(DS.secondaryLabel)
                }
                .buttonStyle(.plain)
                .help(String(localized: "Close tutorial"))
            }
        }
    }
}

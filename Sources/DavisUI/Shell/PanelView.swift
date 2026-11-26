import DavisCore
import SwiftUI

/// The bottom panel: this part shows only the Results tab with its §15 empty
/// state (the card list arrives in a later handoff).
public struct PanelView: View {
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

    public var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                if project.state.results.isEmpty {
                    Text(String(localized: "Results of fits and other analyses appear here."))
                        .font(DS.Fonts.body)
                        .foregroundStyle(DS.secondaryLabel)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(DS.Space.l)
                } else {
                    LazyVStack(alignment: .leading, spacing: DS.Space.s) {
                        ForEach(project.state.results) { card in
                            ResultCardRow(card: card)
                        }
                    }
                    .padding(DS.Space.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DS.textBackground)
        }
        .frame(height: workspace.panelHeight)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) {
            Rectangle().fill(DS.separator).frame(height: 1)
        }
    }

    private var header: some View {
        HStack(spacing: DS.Space.m) {
            Text(String(localized: "Results"))
                .font(DS.Fonts.section)
            Spacer()
            Button {
                workspace.panelVisible = false
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(DS.secondaryLabel)
            }
            .buttonStyle(.plain)
            .help(String(localized: "Hide Panel"))
        }
        .padding(.horizontal, DS.Space.l)
        .frame(height: DS.Size.tabBar)
        .background(DS.controlBackground)
    }
}

/// One result card row (layout follows the §8.5 card pattern).
struct ResultCardRow: View {
    let card: ResultCard

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            Text(card.title)
                .font(DS.Fonts.body)
            if !card.result.parameters.isEmpty {
                HStack(spacing: DS.Space.xl) {
                    ForEach(card.result.parameters.prefix(4), id: \.name) { parameter in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(parameter.name)
                                .font(DS.Fonts.control)
                                .foregroundStyle(DS.secondaryLabel)
                            Text(valueText(parameter))
                                .font(DS.Fonts.data)
                        }
                    }
                }
            }
            if !card.result.message.isEmpty {
                Text(card.result.message)
                    .font(DS.Fonts.dataMeta)
                    .foregroundStyle(DS.secondaryLabel)
            }
        }
        .padding(DS.Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.controlBackground)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.card))
    }

    private func valueText(_ parameter: ParameterResult) -> String {
        parameter.error.isNaN
            ? "\(parameter.value)"
            : "\(parameter.value) ± \(parameter.error)"
    }
}

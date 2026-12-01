import AppKit
import DavisCore
import SwiftUI

/// The bottom panel: Results tab with newest-first cards, search filter, and
/// hover/context actions for Copy, Copy as Markdown, Copy as LaTeX, and Delete (UI §14).
public struct PanelView: View {
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

    @State private var search = ""

    public init(workspace: WorkspaceModel, project: ProjectModel) {
        self.workspace = workspace
        self.project = project
    }

    private var filteredCards: [ResultCard] {
        let newestFirst = Array(project.state.results.reversed())
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return newestFirst }
        return newestFirst.filter { card in
            if card.title.lowercased().contains(query) { return true }
            if card.result.message.lowercased().contains(query) { return true }
            if card.result.parameters.contains(where: { $0.name.lowercased().contains(query) }) {
                return true
            }
            if card.result.statistics.keys.contains(where: { $0.lowercased().contains(query) }) {
                return true
            }
            return false
        }
    }

    public var body: some View {
        let _ = project.revision
        VStack(spacing: 0) {
            header
            ScrollView {
                if project.state.results.isEmpty {
                    Text(String(localized: "Results of fits and other analyses appear here."))
                        .font(DS.Fonts.body)
                        .foregroundStyle(DS.secondaryLabel)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(DS.Space.l)
                } else if filteredCards.isEmpty {
                    Text(String(localized: "No results match \"\(search)\"."))
                        .font(DS.Fonts.body)
                        .foregroundStyle(DS.secondaryLabel)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(DS.Space.l)
                } else {
                    LazyVStack(alignment: .leading, spacing: DS.Space.s) {
                        ForEach(filteredCards) { card in
                            ResultCardRow(
                                card: card,
                                onEditAnalysis: card.derivation.flatMap { did in
                                    guard project.state.derivations[did] != nil else { return nil }
                                    return {
                                        workspace.requestAnalysisResult(did, project: project)
                                    }
                                },
                                onDelete: { deleteCard(card) },
                                onAddToNotebook: {
                                    NotebookActions.add(.result(card.id), context: CommandContext(
                                        project: project, workspace: workspace, window: nil))
                                }
                            )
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
            Rectangle().fill(DS.separator).frame(height: DS.Size.hairline)
        }
    }

    private var header: some View {
        HStack(spacing: DS.Space.m) {
            Text(String(localized: "Results"))
                .font(DS.Fonts.section)
            Spacer()
            HStack(spacing: DS.Space.xs) {
                Image(systemName: "magnifyingglass")
                    .font(DS.Fonts.control)
                    .foregroundStyle(DS.secondaryLabel)
                TextField(String(localized: "Filter results"), text: $search)
                    .textFieldStyle(.plain)
                    .font(DS.Fonts.control)
                    .frame(width: DS.Size.sidebarMin)
                if !search.isEmpty {
                    Button {
                        search = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(DS.Fonts.control)
                            .foregroundStyle(DS.tertiaryLabel)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, DS.Space.s)
            .padding(.vertical, DS.Space.xxs)
            .background(DS.textBackground)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.control))
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.control)
                    .stroke(DS.separator, lineWidth: DS.Size.hairline))
            Button {
                workspace.panelVisible = false
            } label: {
                Image(systemName: "chevron.down")
                    .font(DS.Fonts.dataMeta)
                    .foregroundStyle(DS.secondaryLabel)
            }
            .buttonStyle(.plain)
            .help(String(localized: "Hide Panel"))
        }
        .padding(.horizontal, DS.Space.l)
        .frame(height: DS.Size.tabBar)
        .background(DS.controlBackground)
    }

    private func deleteCard(_ card: ResultCard) {
        let id = card.id
        _ = project.perform(String(localized: "Delete Result")) { state in
            try state.deleteResult(id: id)
        }
    }
}

/// One result card row (UI §14): title + time, parameters grid, statistics line,
/// and hover/context actions for Copy / Copy as Markdown / Copy as LaTeX / Delete.
struct ResultCardRow: View {
    let card: ResultCard
    let onEditAnalysis: (() -> Void)?
    let onDelete: () -> Void
    var onAddToNotebook: (() -> Void)? = nil

    @State private var hovered = false

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            titleRow
            if let study = card.result.study {
                StudyResultSummary(result: study)
            }
            if !card.result.parameters.isEmpty {
                parametersGrid
            }
            if !statisticsLine.isEmpty {
                Text(statisticsLine)
                    .font(DS.Fonts.dataMeta)
                    .foregroundStyle(DS.secondaryLabel)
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
        .onHover { hovered = $0 }
        .contextMenu {
            if let onAddToNotebook {
                Button(String(localized: "Add to Notebook"), action: onAddToNotebook)
            }
            if let onEditAnalysis {
                Button(String(localized: "Edit Analysis"), action: onEditAnalysis)
                Divider()
            }
            Button(String(localized: "Copy")) { copy(ResultFormatter.plainText(card)) }
            Button(String(localized: "Copy as Markdown")) { copy(ResultFormatter.markdown(card)) }
            Button(String(localized: "Copy as LaTeX")) { copy(ResultFormatter.latex(card)) }
            Divider()
            Button(String(localized: "Delete"), role: .destructive, action: onDelete)
        }
    }

    private var titleRow: some View {
        HStack(spacing: DS.Space.s) {
            Text(card.title)
                .font(DS.Fonts.dataHeader)
            Spacer()
            if hovered {
                hoverActions
            } else if let date = card.createdAt {
                Text(Self.timeFormatter.string(from: date))
                    .font(DS.Fonts.dataMeta)
                    .foregroundStyle(DS.tertiaryLabel)
            }
        }
    }

    private var hoverActions: some View {
        HStack(spacing: DS.Space.s) {
            if let onAddToNotebook {
                Button(action: onAddToNotebook) {
                    Label(String(localized: "Add to Notebook"), systemImage: "book.closed")
                        .labelStyle(.iconOnly)
                }
                .help(String(localized: "Add to Notebook"))
            }
            if let onEditAnalysis {
                Button(String(localized: "Edit Analysis"), action: onEditAnalysis)
            }
            Button(String(localized: "Copy")) { copy(ResultFormatter.plainText(card)) }
            Button(String(localized: "Markdown")) { copy(ResultFormatter.markdown(card)) }
            Button(String(localized: "LaTeX")) { copy(ResultFormatter.latex(card)) }
            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
            }
            .help(String(localized: "Delete"))
        }
        .font(DS.Fonts.control)
        .buttonStyle(.borderless)
    }

    private var parametersGrid: some View {
        let columns = [GridItem(.adaptive(minimum: DS.Size.resultParamColumn), alignment: .leading)]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: DS.Space.s) {
            ForEach(card.result.parameters, id: \.name) { parameter in
                VStack(alignment: .leading, spacing: DS.Space.xxs) {
                    Text(parameter.name)
                        .font(DS.Fonts.control)
                        .foregroundStyle(DS.secondaryLabel)
                    Text(valueText(parameter))
                        .font(DS.Fonts.data)
                }
            }
        }
    }

    private var statisticsLine: String {
        card.result.statistics
            .sorted { $0.key < $1.key }
            .map { key, value in
                "\(key) = \(CellFormatter.display(value, format: .automatic(significant: 6)))"
            }
            .joined(separator: " · ")
    }

    private func valueText(_ parameter: ParameterResult) -> String {
        let val = CellFormatter.display(
            parameter.value, format: .automatic(significant: 6))
        if parameter.error.isNaN { return val }
        let err = CellFormatter.display(
            parameter.error, format: .automatic(significant: 4))
        return "\(val) ± \(err)"
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

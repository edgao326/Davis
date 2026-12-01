import DavisCore
import SwiftUI

struct AnalysisInputSummary: View {
    let draft: AnalysisDraft
    let project: ProjectModel
    let workspace: WorkspaceModel

    var body: some View {
        let context = CommandContext(project: project, workspace: workspace, window: nil)
        let input = AnalysisInputReference(spec: draft.spec)
        let table = input.flatMap { project.state.tables[$0.table] }
        let replacementSpec = CommandDefinitions.specUsingCurrentSelection(draft.spec, context: context)
        let replacementOrigin = CommandDefinitions.figureAnalysisSource(context)?.origin
        let canReplace = replacementSpec.map { $0 != draft.spec || replacementOrigin != draft.figureOrigin } ?? false
        if let input {
            LabeledRow(String(localized: "Table")) {
                Text(table?.name ?? String(localized: "Missing table")).font(DS.Fonts.status)
            }
            if !draft.spec.isStudy {
                LabeledRow(String(localized: "Columns")) {
                    let names = input.columns.map { id in
                        table?.columns.first(where: { $0.id == id })?.name ?? String(localized: "Missing column")
                    }
                    Text(names.joined(separator: ", ")).font(DS.Fonts.status)
                }
            }
            if let selection = input.selection {
                LabeledRow(String(localized: "Rows")) {
                    let count = input.selectedRows(selection, limit: table?.rowCount ?? 0).count
                    Text("\(count) selected").font(DS.Fonts.status)
                }
            } else if let rows = input.rows {
                LabeledRow(String(localized: "Rows")) {
                    Text("\(rows.lowerBound + 1)–\(rows.upperBound)").font(DS.Fonts.status)
                }
            }
            HStack {
                Button(String(localized: "Go to Source")) {
                    workspace.openAnalysisSource(draft, project: project)
                }
                .disabled(table == nil)
                .help(String(localized: "Show the pinned input"))
                Button(String(localized: "Use Current Selection")) {
                    guard let replacement = CommandDefinitions.draftUsingCurrentSelection(draft, context: context)
                    else { return }
                    workspace.requestAnalysisChange { $0.presentAnalysis(replacement) }
                }
                .disabled(!canReplace)
                .help(replacementSpec == nil
                    ? String(localized: "Select compatible input columns or a series first.")
                    : String(localized: "Start a draft with these settings and the current selection."))
            }
        }
    }
}

extension WorkspaceModel {
    func openAnalysisFigure(_ draft: AnalysisDraft, state: ProjectState) -> Bool {
        guard let id = draft.targetFigureID, let figure = state.figures[id] else { return false }
        if let origin = draft.figureOrigin {
            guard let layer = figure.layers.first(where: { $0.id == origin.layer }),
                layer.series.contains(where: { $0.id == origin.series })
            else { return false }
            figureSelection = .series(layer: origin.layer, id: origin.series)
        }
        let node = NodeRef.figure(id)
        open(node, in: paneHolding(node), state: state)
        if let layer = draft.figureOrigin?.layer, let range = draft.spec.analysisDataRange {
            if let lo = range.xMin, let hi = range.xMax {
                figureRanges[id] = FigureDataRange(layerID: layer, minX: lo, maxX: hi)
            } else {
                figureRanges[id] = nil
            }
        }
        return true
    }

    func openAnalysisSource(_ draft: AnalysisDraft, project: ProjectModel) {
        if openAnalysisFigure(draft, state: project.state) { return }
        guard let input = AnalysisInputReference(spec: draft.spec),
            let table = project.state.tables[input.table]
        else { return }
        let columns = IndexSet(input.columns.compactMap { id in table.columns.firstIndex { $0.id == id } })
        let node = NodeRef.table(input.table)
        open(node, in: paneHolding(node), state: project.state)
        guard let first = columns.first else { return }
        let rows = input.rows.map { $0.clamped(to: 0..<table.rowCount) }
        let selection: GridSelection
        if let explicit = input.selection,
            let firstRow = input.selectedRows(explicit, limit: table.rowCount).min()
        {
            selection = .rows(input.selectedRows(explicit, limit: table.rowCount), active: firstRow)
        } else if let rows, !rows.isEmpty, input.selection == nil, columns.rangeView.count == 1,
            let last = columns.last
        {
            selection = .cells(
                anchor: GridPoint(row: rows.lowerBound, column: first),
                active: GridPoint(row: rows.upperBound - 1, column: last)
            )
        } else {
            selection = .columns(Set(columns), active: first)
        }
        analysisSourceSelection = TableAnalysisSourceSelection(table: input.table, selection: selection)
    }
}

private extension AnalysisInputReference {
    func selectedRows(_ selection: RowSet, limit: Int) -> Set<Int> {
        let bounds = rows?.clamped(to: 0..<limit) ?? 0..<limit
        return Set(selection.ranges.flatMap { $0.clamped(to: bounds) })
    }
}

struct TableAnalysisSourceSelection: Equatable {
    let id = UUID()
    let table: UUID
    let selection: GridSelection
}

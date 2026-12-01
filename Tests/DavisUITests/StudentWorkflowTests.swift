import AppKit
import DavisCore
import DavisIO
import Testing

@testable import DavisUI

@MainActor
struct StudentWorkflowTests {
    enum Pilot: CaseIterable {
        case reaction, spring

        var csv: String { self == .reaction ? "pilot-reaction.csv" : "pilot-spring.csv" }
        var counts: String { self == .reaction ? "19 used, 1 excluded" : "10 used, 0 excluded" }

        func prepare(in state: inout ProjectState, table: UUID) throws -> (DerivationSpec, [UUID]) {
            if self == .spring {
                try state.setColumnRole(table: table, column: 2, role: .yError)
            }
            let data = try #require(state.tables[table])
            let columns = data.columns.map(\.id)
            switch self {
            case .reaction:
                let input = StudyInput(table: table, roles: [.group: columns[0], .response: columns[1]])
                let box = try state.addDiagnosticFigure(.groupedBox(
                    table: table, response: columns[1], group: columns[0], scope: .all))
                return (.study(StudySpec(question: .compareTwoGroups, method: StatisticsStudyMethod.welchT.id,
                    input: input, settings: [
                        StatisticsStudyMethod.firstGroup: .choice("Dominant"),
                        StatisticsStudyMethod.secondGroup: .choice("Other"),
                    ])), [box])
            case .spring:
                var fit = FitSpec(input: DataRange(table: table, x: columns[0], y: columns[1], yError: columns[2]),
                                  model: .linear)
                fit.weighting = .yError
                return (.fit(fit), [])
            }
        }
    }

    @Test(arguments: Pilot.allCases)
    func liveNotebookSurvivesReopenEditUndoAndFreeze(_ pilot: Pilot) throws {
        let url = try #require(SampleCatalog.sampleDataURL(named: pilot.csv))
        let data = try Data(contentsOf: url)
        let importer = pilot == .reaction
            ? ImportPreviewModel(clipboardText: String(decoding: data, as: UTF8.self))
            : ImportPreviewModel(files: [ImportFile(name: pilot.csv, data: data)], useSavedDefaults: false)
        let project = ProjectModel()
        var table: UUID?
        var analysis: UUID?
        var figures: [UUID] = []
        try project.perform("Import and analyze") { state in
            let id = try #require(importer.apply(to: &state, targetTable: nil).first)
            table = id
            let (spec, diagnostics) = try pilot.prepare(in: &state, table: id)
            analysis = try state.addDerivation(name: "Pilot analysis", spec: spec)
            figures = diagnostics
        }.get()
        let tableID = try #require(table)
        let analysisID = try #require(analysis)
        let card = try #require(project.state.results.first { $0.derivation == analysisID })
        let source = NotebookBlock.Source.result(card.id)
        let conclusion = "Interpret the result in the units of the experiment."
        try project.perform("Write report") { state in
            if pilot == .spring {
                let table = try #require(state.tables[tableID])
                let scatter = PlotFactory.figure(kind: .scatter, table: table, columns: table.columns.map(\.id))
                let series = try #require(scatter.layers.first?.series.first)
                guard case .columns(_, _, _, _, let error, _) = series.source else {
                    Issue.record("Expected scatter data from imported columns")
                    return
                }
                #expect(error == table.columns[2].id)
                state.figures[scatter.id] = scatter
                state.folders[state.rootFolder]?.children.append(.figure(scatter.id))
                figures = [scatter.id, try state.addDiagnosticFigure(.residuals(fit: analysisID))]
            }
            state.addNotebookProse(title: "Interpretation", text: conclusion)
            try state.addNotebookSource(source)
            for figure in figures { try state.addNotebookSource(.figure(figure)) }
        }.get()

        let files = try ProjectCodec.encode(project.state, workspace: WorkspaceState())
        let reopened = try ProjectCodec.decode(files)
        #expect(reopened.warnings.isEmpty)
        let document = ProjectModel(state: reopened.state)
        let initial = try NotebookReport.packet(from: document.state)
        let blockIDs = try #require(document.state.notebook?.blocks.map(\.id))
        #expect(blockIDs.count == figures.count + 2)
        #expect(initial.markdown.contains(pilot.counts))
        #expect(initial.markdown.contains(conclusion))
        #expect(initial.assets.count == figures.count)
        #expect(initial.assets.values.allSatisfy { NSImage(data: $0) != nil })
        let originalRevision = try #require(document.state.derivations[analysisID]?.runRevision)

        try document.perform("Edit source reading") {
            try $0.setCell(table: tableID, column: 1, row: 0, text: pilot == .reaction ? "275" : "2.24")
        }.get()
        #expect(document.state.notebook?.blocks.map(\.id) == blockIDs)
        #expect(document.state.derivations[analysisID]?.runRevision == originalRevision + 1)
        let changed = try NotebookReport.packet(from: document.state)
        #expect(changed.markdown.contains(conclusion))
        #expect(changed.markdown != initial.markdown)
        #expect(changed.assets != initial.assets)
        document.undo()
        #expect(try NotebookReport.packet(from: document.state).markdown == initial.markdown)

        let snapshot = try NotebookReport.capture(source, in: document.state)
        try document.perform("Freeze result") { try $0.freezeNotebookBlock(blockIDs[1], snapshot: snapshot) }.get()
        let frozenFiles = try ProjectCodec.encode(document.state, workspace: reopened.workspace)
        let frozen = try NotebookReport.packet(from: ProjectCodec.decode(frozenFiles).state)
        #expect(frozen.markdown.contains("Status: Frozen"))
        #expect(frozen.markdown.contains(pilot.counts))
        #expect(frozen.assets == initial.assets)

        if pilot == .spring {
            let residuals = NotebookBlock.Source.figure(try #require(figures.last))
            try document.perform("Pause fit") { try $0.setLive(analysisID, false) }.get()
            #expect(document.state.notebookStatus(for: residuals) == .paused)
            try document.perform("Edit paused input") {
                try $0.setCell(table: tableID, column: 1, row: 0, text: "2.24")
            }.get()
            #expect(document.state.notebookStatus(for: residuals) == .stale("Inputs changed while the analysis was paused."))
            #expect(throws: EditError.self) { try NotebookReport.packet(from: document.state) }
        }
    }
}

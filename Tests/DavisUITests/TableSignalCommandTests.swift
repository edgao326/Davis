import DavisCore
import DavisUI
import Foundation
import Testing

@Suite("TableSignalCommandTests")
@MainActor
struct TableSignalCommandTests {
    private func makeTable() throws -> (ProjectModel, WorkspaceModel, UUID) {
        var state = ProjectState()
        let id = try state.addTable(name: "Signals", rows: 4, columns: 3)
        try state.setValues(table: id, column: 0, values: [1, 2, 3, 4])
        try state.setValues(table: id, column: 1, values: [0, 1, 0, 0])
        try state.setValues(table: id, column: 2, values: [1, 1, 2, 3])
        let project = ProjectModel(state: state)
        let workspace = WorkspaceModel()
        workspace.panes = [.init(tabs: [.table(id)], activeTab: .table(id))]
        return (project, workspace, id)
    }

    private func run(_ id: String, _ ctx: CommandContext) throws -> Derivation {
        let command = try #require(CommandRegistry.standard.command(id))
        #expect(command.isEnabled(ctx).isEnabled)
        let before = Set(ctx.state.derivations.keys)
        command.run(ctx)
        let added = Set(ctx.state.derivations.keys).subtracting(before)
        let derivation = try #require(added.first.flatMap { ctx.state.derivations[$0] })
        #expect(ctx.workspace.analysisDraft?.derivationID == derivation.id)
        #expect(ctx.workspace.panes.flatMap(\.tabs).contains(.table(derivation.output.table)))
        return derivation
    }

    @Test func signalCommandsNeedTheRightColumnCount() throws {
        let (project, workspace, _) = try makeTable()
        let ctx = CommandContext(project: project, workspace: workspace, window: nil)
        let registry = CommandRegistry.standard
        workspace.tableSelection = .columns([0], active: 0)
        #expect(registry.command("analysis.autocorrelate")?.isEnabled(ctx).isEnabled == true)
        #expect(registry.command("analysis.frequencyCount")?.isEnabled(ctx).isEnabled == true)
        #expect(registry.command("analysis.correlate")?.isEnabled(ctx).isEnabled == false)
        workspace.tableSelection = .columns([0, 1], active: 1)
        #expect(registry.command("analysis.convolve")?.isEnabled(ctx).isEnabled == true)
        #expect(registry.command("analysis.autocorrelate")?.isEnabled(ctx).isEnabled == false)
    }

    @Test func convolveAndCorrelateWriteLiveOutputs() throws {
        let (project, workspace, id) = try makeTable()
        let ctx = CommandContext(project: project, workspace: workspace, window: nil)
        workspace.tableSelection = .columns([0, 1], active: 1)
        let conv = try run("analysis.convolve", ctx)
        guard case .convolve(let spec) = conv.spec else {
            Issue.record("expected a convolution")
            return
        }
        #expect(spec.operation == .convolve)
        workspace.panes = [.init(tabs: [.table(id)], activeTab: .table(id))]
        workspace.tableSelection = .columns([0, 2], active: 2)
        let corr = try run("analysis.correlate", ctx)
        guard case .correlate(let c) = corr.spec else {
            Issue.record("expected a correlation")
            return
        }
        #expect(c.y != nil)
        #expect(project.state.tables[corr.output.table]?.columns.map(\.name) == ["Lag", "Correlation"])
        #expect(project.state.derivations[corr.id]?.result?.statistics["peakLag"] != nil)
        #expect(project.state.derivations[conv.id]?.result?.statistics["n"] == 4)
    }

    @Test func frequencyCountCommandBinsTheSelectedColumn() throws {
        let (project, workspace, _) = try makeTable()
        let ctx = CommandContext(project: project, workspace: workspace, window: nil)
        workspace.tableSelection = .columns([2], active: 2)
        let d = try run("analysis.frequencyCount", ctx)
        let output = try #require(project.state.tables[d.output.table])
        #expect(output.columns.map(\.name) == ["Bins", "Quantity", "Sum", "Percent"])
        guard case .number(let percent) = output.columns[3].values else {
            Issue.record("expected numbers")
            return
        }
        #expect(percent.last == 100)
    }

    @Test func statisticsMenuExposesSummariesAndBothCorrelations() throws {
        let (project, workspace, source) = try makeTable()
        let ctx = CommandContext(project: project, workspace: workspace, window: nil)
        let registry = CommandRegistry.standard
        #expect(registry.menuItems("Statistics").map(\.id) == [
            "table.statisticsColumns", "table.statisticsRows", "statistics.quartiles",
            "analysis.frequencyCount", "statistics.pearson", "statistics.spearman",
            "study.summarizeByGroup", "study.compareWithValue", "study.compareTwoGroups",
            "study.compareGroups", "study.testAssociation",
        ])
        try project.perform("Make third column text") {
            try $0.setColumnType(table: source, column: 2, type: "text")
        }.get()
        workspace.tableSelection = .columns([0, 2], active: 2)
        #expect(registry.command("statistics.pearson")?.isEnabled(ctx).isEnabled == false)
        let quartiles = try run("statistics.quartiles", ctx)
        #expect(project.state.tables[quartiles.output.table]?.rowCount == 1)
        let sourceTable = try #require(project.state.tables[source])
        let numericIDs = sourceTable.columns.prefix(2).map(\.id)

        for (id, kind, columnName) in [
            ("statistics.pearson", StatisticsKind.pearson, "Pearson r"),
            ("statistics.spearman", StatisticsKind.spearman, "Spearman ρ"),
        ] {
            workspace.panes = [.init(tabs: [.table(source)], activeTab: .table(source))]
            workspace.tableSelection = .columns([0, 1], active: 1)
            let d = try run(id, ctx)
            let table = try #require(project.state.tables[d.output.table])
            #expect(table.columns.map(\.name) == ["Column 1", "Column 2", "n", columnName])
            #expect(d.result?.statistics["n"] == 4)
            #expect(d.spec == .statistics(.init(table: source, columns: numericIDs, kind: kind)))
        }
    }

    @Test func matrixRowAndColumnCommandsEditTheSelection() throws {
        var state = ProjectState()
        let id = try state.addMatrix(name: "M", rows: 3, columns: 3)
        state.matrices[id]?.values = (0..<9).map(Double.init)
        let project = ProjectModel(state: state)
        let workspace = WorkspaceModel()
        workspace.panes = [.init(tabs: [.matrix(id)], activeTab: .matrix(id))]
        let ctx = CommandContext(project: project, workspace: workspace, window: nil)
        let registry = CommandRegistry.standard
        workspace.matrixSelection = .columns([1], active: 1)
        #expect(registry.command("matrix.deleteRows")?.isEnabled(ctx).isEnabled == false)
        registry.command("matrix.insertColumns")?.run(ctx)
        #expect(project.state.matrices[id]?.columns == 4)
        workspace.matrixSelection = .rows([0, 2], active: 2)
        registry.command("matrix.deleteRows")?.run(ctx)
        #expect(project.state.matrices[id]?.rows == 1)
        #expect(project.state.matrices[id]?.values.filter { !$0.isNaN } == [3, 4, 5])
        workspace.matrixSelection = .cells(anchor: .init(row: 0, column: 0), active: .init(row: 0, column: 0))
        registry.command("matrix.clear")?.run(ctx)
        #expect(project.state.matrices[id]?.values.first?.isNaN == true)
        project.undo()
        #expect(project.state.matrices[id]?.values.first == 3)
    }
}

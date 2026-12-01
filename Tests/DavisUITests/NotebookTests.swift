import AppKit
import DavisCore
@testable import DavisUI
import Testing

@MainActor
struct NotebookTests {
    @Test func proseBindingIgnoresLateWriteAfterBlockRemoval() throws {
        let project = ProjectModel()
        let workspace = WorkspaceModel()
        let view = NotebookView(project: project, workspace: workspace)
        try project.perform("Add Prose") { $0.addNotebookProse(title: "Notes", text: "Original") }.get()
        let block = try #require(project.state.notebook?.blocks.first)
        let binding = view.proseBinding(for: block.id, fallback: "Original")
        binding.wrappedValue = "Edited"
        #expect(binding.wrappedValue == "Edited")

        try project.perform("Remove Notebook Block") { try $0.removeNotebookBlock(block.id) }.get()
        let revision = project.revision
        binding.wrappedValue = "Late write"
        #expect(project.state.notebook?.blocks.isEmpty == true)
        #expect(project.revision == revision)
        #expect(workspace.notebookMessage == nil)

        project.undo()
        #expect(project.state.notebook?.blocks.first?.id == block.id)
        #expect(project.state.notebook?.blocks.first?.content == .prose("Edited"))
    }

    @Test func reportCommandsUseTheRegistryAndKeepOneNotebookTab() throws {
        let project = ProjectModel()
        let workspace = WorkspaceModel()
        let context = CommandContext(project: project, workspace: workspace, window: nil)
        let registry = CommandRegistry.standard
        let tasks = FunctionBarTask.tasks(in: registry)
        let open = try #require(tasks.first { $0.commandID == "view.notebook" })
        let add = try #require(tasks.first { $0.commandID == "report.addToNotebook" })
        #expect(open.group == .report)
        #expect(open.run(in: registry, context: context))
        #expect(workspace.activeItem == project.state.notebookNode)
        #expect(project.state.notebook == nil)
        #expect(add.availability(in: registry, context: context)?.isEnabled == false)

        var figureID: UUID?
        try project.perform("Figure") { figureID = try $0.addFigure(name: "Trend") }.get()
        let id = try #require(figureID)
        workspace.openInSplit(.figure(id), state: project.state)
        #expect(add.run(in: registry, context: context))
        #expect(project.state.notebook?.blocks.first?.content == .linked(.figure(id)))
        #expect(workspace.activeItem == project.state.notebookNode)
        #expect(workspace.panes.flatMap(\.tabs).filter { $0 == project.state.notebookNode }.count == 1)
        let sourceAction = try #require(NotebookActions.sourceAction(.figure(id), context: context))
        sourceAction()
        #expect(workspace.activeItem == .figure(id))
    }

    @Test func exportReconcilesLiveFitAndFreezesSelfContainedFigures() throws {
        var state = ProjectState()
        let table = try state.addTable(name: "Water", rows: 4, columns: 2)
        try state.setValues(table: table, column: 0, values: [0, 1, 2, 3])
        try state.setValues(table: table, column: 1, values: [3, 5, 7, 9])
        state.tables[table]?.columns[1].unit = "°C"
        let columns = try #require(state.tables[table]?.columns.map(\.id))
        let input = DataRange(table: table, x: columns[0], y: columns[1])
        let fit = try state.addDerivation(name: "Trend", spec: .fit(FitSpec(input: input, model: .linear)))
        DerivationEngine.update(&state)
        let result = try #require(state.results.first)
        let figure = try state.addFigure(name: "../Cooling [trial]")
        let layer = try #require(state.figures[figure]?.layers.first?.id)
        try state.addSeries(figure: figure, layer: layer, series: Series(
            id: UUID(), label: "Temperature", kind: .line,
            source: .columns(table: table, x: columns[0], y: columns[1], xError: nil, yError: nil, extra: [])))
        let source = NotebookBlock.Source.figure(figure)
        state.setNotebookTitle("Cooling experiment")
        state.addNotebookProse(title: "Interpretation", text: "The study ran for three seconds.")
        try state.addNotebookSource(.result(result.id))
        try state.addNotebookSource(source)
        let assetBlock = try #require(state.notebook?.blocks.last)
        try state.setValues(table: table, column: 1, values: [3, 6, 9, 12])
        let updated = try NotebookReport.packet(from: state)
        #expect(updated.markdown.contains("Analysis revision: 2"))
        #expect(updated.markdown.contains("°C"))
        #expect(updated.markdown.contains("Rows: 4 used, 0 excluded"))
        #expect(updated.markdown.contains("Settings:"))
        #expect(state.derivations[fit]?.runRevision == 1)
        let name = "\(assetBlock.id.uuidString.lowercased()).png"
        #expect(updated.markdown.contains("](figures/\(name))"))
        let image = try #require(updated.assets[name])
        #expect(NSImage(data: image) != nil)

        let snapshot = try NotebookReport.capture(source, in: state)
        try state.freezeNotebookBlock(assetBlock.id, snapshot: snapshot)
        try state.delete(.figure(figure))
        let frozen = try NotebookReport.packet(from: state)
        #expect(frozen.markdown.contains("Status: Frozen"))
        #expect(frozen.assets[name] == image)
        let reportDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: reportDirectory) }
        try frozen.write(to: reportDirectory)
        let markdown = try String(contentsOf: reportDirectory.appendingPathComponent("Report.md"), encoding: .utf8)
        let path = try #require(markdown.range(of: "](figures/", options: .backwards))
        let relativeAsset = try #require(markdown[path.upperBound...].split(separator: ")").first)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let assetURL = reportDirectory.appendingPathComponent("figures/\(relativeAsset)")
        #expect(NSImage(contentsOf: assetURL) != nil)

        try state.setLive(fit, false)
        do {
            _ = try NotebookReport.packet(from: state)
            Issue.record("Export accepted stale data")
        } catch let error as EditError {
            #expect(error.message.contains("Inputs changed while the analysis was paused."))
        }
        try state.deleteResult(id: result.id)
        do {
            _ = try NotebookReport.packet(from: state)
            Issue.record("Export accepted an unavailable result")
        } catch let error as EditError {
            #expect(error.message.contains("The result was removed."))
        }
    }
}

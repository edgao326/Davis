import AppKit
import Testing

@testable import DavisUI

@MainActor
@Test func functionBarTasksUseNativeCommandAvailabilityAndDispatch() throws {
    let registry = CommandRegistry.standard
    let tasks = FunctionBarTask.tasks(in: registry)
    #expect(FunctionBarGroup.allCases.map(\.title) == ["Data", "Explore", "Analyze", "Plot", "Report"])
    let symbols = FunctionBarGroup.allCases.map(\.symbol)
    #expect(Set(symbols).count == symbols.count)
    #expect(symbols.allSatisfy { NSImage(systemSymbolName: $0, accessibilityDescription: nil) != nil })
    #expect(Set(tasks.map(\.commandID)).count == tasks.count)
    let primaryDataCommands = tasks.filter { $0.group == .data && !$0.secondary }.map(\.commandID)
    #expect(primaryDataCommands.contains("edit.pastePreview"))
    #expect(primaryDataCommands.contains("table.prepare"))

    let project = ProjectModel()
    let workspace = WorkspaceModel()
    let context = CommandContext(project: project, workspace: workspace, window: nil)
    for task in tasks {
        let command = try #require(registry.command(task.commandID))
        #expect(registry.menuItems(command.topMenu).contains { $0.id == task.commandID })
        #expect(task.availability(in: registry, context: context) == command.isEnabled(context))
    }
    let gallery = try #require(tasks.first { $0.commandID == "plot.gallery" })
    #expect(!gallery.run(in: registry, context: context))
    #expect(!workspace.plotGalleryPresented)

    let newTable = try #require(tasks.first { $0.commandID == "file.newTable" })
    #expect(newTable.run(in: registry, context: context))
    #expect(project.state.tables.count == 1)
    #expect(gallery.run(in: registry, context: context))
    #expect(workspace.plotGalleryPresented)
    #expect(CommandRegistry.run("plot.gallery", registry: registry, context: context))
    #expect(!workspace.plotGalleryPresented)
}

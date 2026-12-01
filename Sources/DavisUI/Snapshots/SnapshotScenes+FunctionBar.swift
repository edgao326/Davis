import SwiftUI

extension SnapshotScenes {
    static let functionBarSceneNames = ["function-bar-table", "function-bar-figure", "function-bar-overflow"]

    static func functionBarScene(_ name: String) -> (AnyView, CGSize)? {
        let document: DavisDocument
        switch name {
        case "function-bar-table":
            document = gridDocument()
            CommandRegistry.run("analysis.fit.wizard", registry: .standard, context: context(for: document))
        case "function-bar-figure":
            document = figureS03Document(includeQuadraticFit: false)
            document.workspace.closeSplit()
            CommandRegistry.run("analysis.quickFit.linear", registry: .standard, context: context(for: document))
        case "function-bar-overflow":
            document = minSizeDocument()
        default:
            return nil
        }
        return (AnyView(ProjectWindow(document: document)), name == "function-bar-overflow" ? minSize : defaultSize)
    }

    private static func context(for document: DavisDocument) -> CommandContext {
        CommandContext(project: document.project, workspace: document.workspace, window: nil)
    }
}

import DavisCore
import SwiftUI

/// Item kind → editor view + inspector tabs. Registered once; Part 3 adds the
/// figure editor without touching the shell (architecture §12).
public struct EditorRegistration {
    /// Inspector tab names this editor provides, in order.
    public var inspectorTabs: [String]
    public var make: (NodeRef, ProjectModel, WorkspaceModel) -> AnyView
    /// The inspector content for one of `inspectorTabs`.
    public var inspector: (String, NodeRef, ProjectModel, WorkspaceModel) -> AnyView

    public init(
        inspectorTabs: [String],
        make: @escaping (NodeRef, ProjectModel, WorkspaceModel) -> AnyView,
        inspector: @escaping (String, NodeRef, ProjectModel, WorkspaceModel) -> AnyView
    ) {
        self.inspectorTabs = inspectorTabs
        self.make = make
        self.inspector = inspector
    }
}

public enum EditorRegistry {
    private static var registrations: [String: EditorRegistration] = [:]

    /// Registers `registration` for a kind key ("table", "matrix", "note", "figure").
    public static func register(_ kind: String, _ registration: EditorRegistration) {
        registrations[kind] = registration
    }

    public static func registration(for node: NodeRef) -> EditorRegistration? {
        registrations[kindKey(node)]
    }

    public static func kindKey(_ node: NodeRef) -> String {
        switch node {
        case .table: return "table"
        case .matrix: return "matrix"
        case .figure: return "figure"
        case .note: return "note"
        case .notebook: return "notebook"
        case .folder: return "folder"
        }
    }

    public static func editor(
        for node: NodeRef, project: ProjectModel, workspace: WorkspaceModel
    ) -> AnyView {
        guard let registration = registration(for: node) else {
            return AnyView(
                Text(String(localized: "This item cannot be shown."))
                    .foregroundStyle(DS.secondaryLabel))
        }
        return registration.make(node, project, workspace)
    }

    /// The SF Symbol for an item kind (UI §2.4).
    public static func symbol(for node: NodeRef, derived: Bool = false) -> String {
        switch node {
        case .table: return "tablecells"
        case .matrix: return "square.grid.3x3"
        case .figure: return "chart.xyaxis.line"
        case .note: return "doc.text"
        case .notebook: return "book.closed"
        case .folder: return "folder"
        }
    }
}

import DavisCore
import SwiftUI

/// The inspector column: a tab control showing only the tabs the focused
/// editor provides, then the tab's content (UI §8.4).
public struct InspectorHost: View {
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

    public var body: some View {
        VStack(spacing: 0) {
            let tabs = currentTabs()
            if tabs.isEmpty {
                ContentUnavailableView(
                    String(localized: "No Selection"),
                    systemImage: "sidebar.right",
                    description: Text(String(localized: "Open a table, graph or note to see its settings here.")))
            } else {
                if tabs.count >= 2 {
                    Picker(
                        String(localized: "Inspector scope"),
                        selection: $workspace.inspectorTab
                    ) {
                        ForEach(tabs, id: \.self) { tab in
                            Text(tab).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .controlSize(.small)
                    .padding(DS.Space.m)
                }
                if ownsScroll {
                    // Figure and Analysis tabs own their scrolling; keep the
                    // Analysis footer outside it instead of nesting scroll views.
                    inspectorContent(tabs: tabs)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: DS.Space.m) {
                            inspectorContent(tabs: tabs)
                        }
                        .padding(.vertical, DS.Space.s)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(DS.controlBackground)
        .onAppear { syncTab(tabs: currentTabs()) }
        .onChange(of: workspace.activeItem) { syncTab(tabs: currentTabs()) }
    }

    private var ownsScroll: Bool {
        if case .figure = workspace.activeItem { return true }
        return workspace.inspectorTab == "Analysis"
    }

    private func currentTabs() -> [String] {
        let _ = project.revision
        let hasAnalysis = workspace.analysisPresentation != nil
        if case .figure(let id) = workspace.activeItem, project.state.figures[id]?.plot3D != nil {
            return hasAnalysis ? ["Format", "Analysis"] : ["Format"]
        }
        guard let node = workspace.activeItem,
            let registration = EditorRegistry.registration(for: node)
        else { return hasAnalysis ? ["Analysis"] : [] }
        let tabs = registration.inspectorTabs
        return hasAnalysis && !tabs.contains("Analysis") ? tabs + ["Analysis"] : tabs
    }

    private func syncTab(tabs: [String]) {
        if !tabs.contains(workspace.inspectorTab), let first = tabs.first {
            workspace.inspectorTab = first
        }
    }

    @ViewBuilder
    private func inspectorContent(tabs: [String]) -> some View {
        if workspace.inspectorTab == "Analysis", tabs.contains("Analysis") {
            AnalysisTab(figureID: nil, project: project, workspace: workspace)
        } else if case .figure(let id) = workspace.activeItem, project.state.figures[id]?.plot3D != nil {
            Plot3DInspector(figureID: id, project: project)
        } else if let node = workspace.activeItem,
            let registration = EditorRegistry.registration(for: node)
        {
            registration.inspector(workspace.inspectorTab, node, project, workspace)
        }
    }
}

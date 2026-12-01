import DavisCore
import DavisPlot
import Foundation

/// Tabs, split, focus and panel/sidebar state for one window (UI §3, §6).
/// Persisted as `WorkspaceState` inside the project package.
@Observable
public final class WorkspaceModel {
    public var panes: [WorkspaceState.Pane]
    public var focusedPane: Int
    public var splitVisible: Bool
    public var divider: Double
    public var sidebarVisible: Bool
    public var sidebarWidth: Double
    public var inspectorVisible: Bool
    public var inspectorWidth: Double
    public var inspectorTab: String
    public var panelVisible: Bool
    public var panelHeight: Double
    public var panelTab: String
    public var expandedNodes: Set<UUID>

    /// The sidebar selection (and the item the focused pane drives).
    public var selection: NodeRef?
    /// The node currently being renamed in place.
    public var renaming: NodeRef?
    /// The sidebar filter text.
    public var filter = ""
    /// The status bar's centre slot: a hint from the active tool, editor or
    /// a multi-step action; empty otherwise (UI §14).
    public var hint = ""
    /// The status bar's right slot: statistics over the editor's cell
    /// selection; clicking copies them (UI §7).
    public var selectionStats: SelectionStatistics?
    var tableStatisticsSelections: [UUID: GridSelection] = [:]
    /// The grid selection of the focused table editor (drives command
    /// availability and the inspector's Column section).
    public var tableSelection: GridSelection?
    /// The grid selection of the focused matrix editor.
    public var matrixSelection: GridSelection?
    /// Actions the focused table editor installed (copy, paste, sheets, …).
    public var tableActions: TableActions?
    /// A sheet a command asked the focused table editor to show.
    public var sheetRequest: TableSheet?
    /// A sheet a command asked the focused matrix editor to show.
    public var matrixSheet: MatrixSheet?
    /// Column index the inspector's formula editor should focus (set by
    /// Edit Formula… ⌥⌘= and the formula column selection).
    public var formulaFocus: Int?
    /// Snapshots render the function browser inline (a popover would be a
    /// separate window and invisible to the capture).
    public var showFunctionBrowser = false
    /// Active Import Data sheet model when files are queued for import.
    public var importModel: ImportPreviewModel?
    /// Active Import Image as Matrix sheet model.
    public var imageImportModel: ImageImportModel?
    /// Whether the Find & Replace bar is shown for the active table or note.
    public var findBarVisible = false
    /// Active figure canvas tool (UI §8.3).
    public var activeTool: CanvasToolKind = .pointer
    /// Currently selected element in the active figure (UI §8.2).
    public var figureSelection: ElementRef = .figure
    /// Active X data range per figure, set by the Range tool and offered to analyses.
    public var figureRanges: [UUID: FigureDataRange] = [:]
    /// Active uncommitted analysis draft shown in the Analysis inspector tab.
    public internal(set) var analysisDraft: AnalysisDraft?
    var analysisPresentation: AnalysisPresentation?
    var notebookMessage: String?
    var pendingAnalysisChange: ((WorkspaceModel) -> Void)?
    var analysisOrigins: [UUID: AnalysisFigureOrigin] = [:]
    var analysisSourceSelection: TableAnalysisSourceSelection?
    /// Non-committed preview curve overlay drawn on the active figure canvas.
    public var analysisPreview: AnalysisPreviewData?
    /// Actions exposed by the focused figure editor (zoom, rescale).
    public var figureActions: FigureActions?
    var figureSeriesDataRequest: FigureSeriesDataRequest?
    /// Cursor coordinates in data units when hovering a figure plot area.
    public var cursorCoords = ""
    /// Whether the Plot Gallery popover is open.
    public var plotGalleryPresented = false
    var surfaceFunctionPresented = false
    var functionCurvePresented = false

    public init(state: WorkspaceState = WorkspaceState()) {
        panes = state.panes
        focusedPane = min(state.focusedPane, max(state.panes.count - 1, 0))
        // Early sample workspaces focused pane 1 but omitted the split flag.
        // Restore that pane rather than directing commands into a hidden editor.
        splitVisible = state.panes.count > 1 && (state.splitVisible || state.focusedPane > 0)
        divider = state.divider
        sidebarVisible = state.sidebarVisible
        sidebarWidth = state.sidebarWidth
        inspectorVisible = state.inspectorVisible
        inspectorWidth = state.inspectorWidth
        inspectorTab = state.inspectorTab
        panelVisible = state.panelVisible
        panelHeight = state.panelHeight
        panelTab = state.panelTab
        expandedNodes = Set(state.expandedNodes)
    }

    public func workspaceState() -> WorkspaceState {
        var state = WorkspaceState()
        state.panes = splitVisible ? panes : [panes.first ?? WorkspaceState.Pane()]
        state.focusedPane = focusedPane
        state.splitVisible = splitVisible
        state.divider = divider
        state.sidebarVisible = sidebarVisible
        state.sidebarWidth = sidebarWidth
        state.inspectorVisible = inspectorVisible
        state.inspectorWidth = inspectorWidth
        state.inspectorTab = inspectorTab
        state.panelVisible = panelVisible
        state.panelHeight = panelHeight
        state.panelTab = panelTab
        state.expandedNodes = Array(expandedNodes)
        return state
    }

    /// The active tab of the focused pane, if any.
    public var activeItem: NodeRef? {
        pane(at: focusedPane)?.activeTab
    }

    func pane(at index: Int) -> WorkspaceState.Pane? {
        guard panes.indices.contains(index) else { return nil }
        return panes[index]
    }

    func focusFigure(_ id: UUID) {
        guard activeItem != .figure(id), splitVisible,
            let pane = panes.firstIndex(where: { $0.activeTab == .figure(id) })
        else { return }
        focusedPane = pane
    }

    /// The pane index the `node` is open in, if any.
    public func paneHolding(_ node: NodeRef) -> Int? {
        panes.indices.first { panes[$0].tabs.contains(node) }
    }

    /// Selects `node` in the sidebar and shows it in `pane` (focused by
    /// default): activates the existing tab or appends a new one.
    public func open(_ node: NodeRef, in pane: Int? = nil, state: ProjectState) {
        let target = pane ?? focusedPane
        guard panes.indices.contains(target) else { return }
        selection = node
        focusedPane = target
        if let existing = panes[target].tabs.firstIndex(of: node) {
            panes[target].activeTab = panes[target].tabs[existing]
        } else {
            panes[target].tabs.append(node)
            panes[target].activeTab = node
        }
        if let parent = state.parent(of: node) { expandedNodes.insert(parent) }
    }

    /// Makes the split visible and opens `node` in the other pane.
    public func openInSplit(_ node: NodeRef, state: ProjectState) {
        if !splitVisible {
            splitVisible = true
            while panes.count < 2 { panes.append(WorkspaceState.Pane()) }
        }
        let other = focusedPane == 0 ? 1 : 0
        if let home = paneHolding(node), home == focusedPane {
            panes[home].tabs.removeAll { $0 == node }
            if panes[home].activeTab == node {
                panes[home].activeTab = panes[home].tabs.last
            }
        }
        open(node, in: other, state: state)
    }

    public func closeSplit() {
        guard splitVisible else { return }
        let closing = focusedPane == 0 ? 1 : 0
        guard var survivingPane = pane(at: focusedPane), let closingPane = pane(at: closing) else { return }
        // Tabs of the closed pane move to the surviving one, preserving order.
        for tab in closingPane.tabs where !survivingPane.tabs.contains(tab) {
            survivingPane.tabs.append(tab)
        }
        if survivingPane.activeTab == nil {
            survivingPane.activeTab = survivingPane.tabs.last
        }
        focusedPane = 0
        panes = [survivingPane]
        splitVisible = false
    }

    public func activateTab(_ node: NodeRef, pane: Int) {
        guard let currentPane = self.pane(at: pane) else { return }
        focusedPane = pane
        if currentPane.tabs.contains(node) {
            panes[pane].activeTab = node
            selection = node
        }
    }

    /// Closes a tab. The item itself stays in the sidebar.
    public func closeTab(_ node: NodeRef, pane: Int) {
        guard panes.indices.contains(pane), panes[pane].tabs.contains(node) else { return }
        panes[pane].tabs.removeAll { $0 == node }
        if panes[pane].activeTab == node {
            panes[pane].activeTab = panes[pane].tabs.last
        }
        if splitVisible, panes[pane].tabs.isEmpty {
            closeSplit()
        }
    }

    /// The active tab of the focused pane — Close Tab (⌘W) uses this.
    public func closeActiveTab() {
        if let active = activeItem {
            closeTab(active, pane: focusedPane)
        }
    }

    /// Reorders a tab inside its pane (drag).
    public func moveTab(_ node: NodeRef, pane: Int, to index: Int) {
        guard let from = self.pane(at: pane)?.tabs.firstIndex(of: node) else { return }
        let tab = panes[pane].tabs.remove(at: from)
        let target = min(max(index - (from < index ? 1 : 0), 0), panes[pane].tabs.count)
        panes[pane].tabs.insert(tab, at: target)
    }

    /// Moves a tab to the other pane ("Move to Other Pane" in the tab menu).
    public func moveToOtherPane(_ node: NodeRef, pane: Int) {
        let other = pane == 0 ? 1 : 0
        guard splitVisible, panes.indices.contains(other),
            self.pane(at: pane)?.tabs.contains(node) == true
        else { return }
        panes[pane].tabs.removeAll { $0 == node }
        if panes[pane].activeTab == node {
            panes[pane].activeTab = panes[pane].tabs.last
        }
        if !panes[other].tabs.contains(node) { panes[other].tabs.append(node) }
        panes[other].activeTab = node
        focusedPane = other
        if panes[pane].tabs.isEmpty { closeSplit() }
    }

    public func selectNextTab() { cycleTab(by: 1) }
    public func selectPreviousTab() { cycleTab(by: -1) }

    private func cycleTab(by offset: Int) {
        guard let pane = pane(at: focusedPane), !pane.tabs.isEmpty else { return }
        let current = pane.activeTab.flatMap { pane.tabs.firstIndex(of: $0) } ?? 0
        let next = (current + offset + pane.tabs.count) % pane.tabs.count
        activateTab(pane.tabs[next], pane: focusedPane)
    }

    /// Removes tabs pointing at items that no longer exist.
    public func pruneTabs(state: ProjectState) {
        for index in panes.indices {
            panes[index].tabs = panes[index].tabs.filter {
                state.itemName($0) != nil
            }
            if let active = panes[index].activeTab,
                !panes[index].tabs.contains(active)
            {
                panes[index].activeTab = panes[index].tabs.last
            }
        }
        if let selected = selection, state.itemName(selected) == nil {
            selection = nil
        }
        if let renaming, state.itemName(renaming) == nil {
            self.renaming = nil
        }
    }
}

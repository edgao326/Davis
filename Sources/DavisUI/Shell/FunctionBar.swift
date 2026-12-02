import DavisCore
import SwiftUI

enum FunctionBarGroup: String, CaseIterable, Identifiable {
    case data, explore, analyze, plot, report

    var id: Self { self }

    var title: String {
        switch self {
        case .data: String(localized: "Data")
        case .explore: String(localized: "Explore")
        case .analyze: String(localized: "Analyze")
        case .plot: String(localized: "Plot")
        case .report: String(localized: "Report")
        }
    }

    var symbol: String {
        switch self {
        case .data: "tablecells"
        case .explore: "chart.bar.xaxis"
        case .analyze: "function"
        case .plot: "chart.xyaxis.line"
        case .report: "doc.richtext"
        }
    }
}

struct FunctionBarTask: Identifiable {
    let group: FunctionBarGroup
    let commandID: String
    let label: String?
    var subgroup: String?
    var secondary: Bool

    var id: String { commandID }

    init(
        _ group: FunctionBarGroup, _ commandID: String, _ label: String? = nil,
        subgroup: String? = nil, secondary: Bool = false
    ) {
        self.group = group
        self.commandID = commandID
        self.label = label
        self.subgroup = subgroup
        self.secondary = secondary
    }

    static func tasks(in registry: CommandRegistry) -> [Self] {
        let fit = String(localized: "Quick Fit")
        let signal = String(localized: "Process a Signal")
        let relationship = String(localized: "Check a Relationship")
        return ([
            Self(.data, "file.importData", String(localized: "Import…")),
            Self(.data, "file.newTable", String(localized: "New Table")),
            Self(.data, "edit.paste"),
            Self(.data, "file.importImage", secondary: true),
            Self(.explore, "table.statisticsColumns", String(localized: "Summarize")),
            Self(.explore, "analysis.frequencyCount", String(localized: "Count Values")),
            Self(.explore, "statistics.pearson", subgroup: relationship),
            Self(.explore, "statistics.spearman", subgroup: relationship),
            Self(.explore, "table.statisticsRows", secondary: true),
            Self(.explore, "statistics.quartiles", secondary: true),
            Self(.analyze, "analysis.fit.wizard", String(localized: "Fit a Relationship…")),
            Self(.analyze, "analysis.fit.multipeak", secondary: true),
            Self(.analyze, "analysis.fit.custom", secondary: true),
        ] + registry.menuItems("Analysis").compactMap { command in
            if command.submenus == ["Quick Fit"] {
                return Self(.analyze, command.id, subgroup: fit)
            }
            if command.section == 1 || command.section == 3 {
                return Self(.analyze, command.id, subgroup: signal)
            }
            return nil
        } + [
            Self(.plot, "plot.gallery", String(localized: "Create Graph…")),
            Self(.plot, "figure.addSeries", String(localized: "Add Series…")),
            Self(.plot, "figure.addUncertainty", String(localized: "Add Uncertainty…")),
            Self(.plot, "plot.function", secondary: true),
            Self(.plot, "plot.stackedHistogram", secondary: true),
        ] + CommandDefinitions.featureFunctionBarTasks.filter { $0.group == .report } + [
            Self(.report, "view.results", String(localized: "Open Results")),
            Self(.report, "file.exportResults"),
            Self(.report, "file.exportCSV"),
            Self(.report, "file.exportFigure"),
            Self(.report, "file.exportLatex", secondary: true),
            Self(.report, "file.exportAllFigures", secondary: true),
        ] + CommandDefinitions.featureFunctionBarTasks.filter { $0.group != .report })
            .filter { registry.command($0.commandID) != nil }
    }

    func availability(in registry: CommandRegistry, context: CommandContext) -> CommandAvailability? {
        registry.command(commandID)?.isEnabled(context)
    }

    @discardableResult
    func run(in registry: CommandRegistry, context: CommandContext) -> Bool {
        CommandRegistry.run(commandID, registry: registry, context: context)
    }
}

struct FunctionBar: ToolbarContent {
    let context: CommandContext
    let compact: Bool

    private var registry: CommandRegistry { .standard }

    var body: some ToolbarContent {
        let _ = context.project.revision
        let tasks = FunctionBarTask.tasks(in: registry)
        ToolbarItemGroup(placement: .primaryAction) {
            ForEach(FunctionBarGroup.allCases) { group in
                let items = tasks.filter { $0.group == group && (!compact || !$0.secondary) }
                if group == .plot {
                    groupMenu(group, tasks: items)
                        .popover(isPresented: Binding(
                            get: { context.workspace.plotGalleryPresented },
                            set: { context.workspace.plotGalleryPresented = $0 }
                        )) { plotGallery }
                } else {
                    groupMenu(group, tasks: items)
                }
            }
            if compact {
                Menu {
                    forWindowCommand("view.quickActions")
                    forWindowCommand("view.showInspector")
                    Divider()
                    ForEach(FunctionBarGroup.allCases) { group in
                        let items = tasks.filter { $0.group == group && $0.secondary }
                        if !items.isEmpty {
                            Menu(group.title) { menuItems(items) }
                        }
                    }
                } label: {
                    Label(String(localized: "More"), systemImage: "ellipsis.circle")
                        .labelStyle(.iconOnly)
                }
                .fixedSize()
                .help(String(localized: "More actions"))
            } else {
                action("view.quickActions", title: String(localized: "Quick Actions"), symbol: "magnifyingglass")
                action("view.showInspector", title: String(localized: "Inspector"), symbol: "sidebar.right")
            }
        }
    }

    private func groupMenu(_ group: FunctionBarGroup, tasks: [FunctionBarTask]) -> some View {
        Menu {
            menuItems(tasks)
        } label: {
            FunctionBarLabel(title: group.title, symbol: group.symbol)
        }
        .fixedSize()
            .help(group.title)
    }

    private var plotGallery: some View {
        var gallery = PlotGalleryView(
            table: CommandDefinitions.activeTable(context).flatMap { context.state.tables[$0] },
            selectedColumns: context.workspace.tableSelection?.selectedColumnIndices ?? [],
            onDecayFit: CommandDefinitions.canPlotAndFitDecay(context) ? {
                context.workspace.plotGalleryPresented = false
                CommandDefinitions.plotAndFitDecay(context)
            } : nil
        ) { kind in
            context.workspace.plotGalleryPresented = false
            CommandDefinitions.createPlotFromActiveTable(kind: kind, context: context)
        }
        gallery.diagnosticContext = context
        return gallery
    }

    @ViewBuilder
    private func menuItems(_ tasks: [FunctionBarTask]) -> some View {
        let subgroups = Array(Set(tasks.compactMap(\.subgroup))).sorted()
        ForEach(tasks.filter { $0.subgroup == nil }) { task in taskButton(task) }
        ForEach(subgroups, id: \.self) { group in
            Menu(group) {
                ForEach(tasks.filter { $0.subgroup == group }) { task in taskButton(task) }
            }
        }
    }

    @ViewBuilder
    private func taskButton(_ task: FunctionBarTask) -> some View {
        if let command = registry.command(task.commandID) {
            switch task.availability(in: registry, context: context) {
            case .enabled:
                Button(task.label ?? command.title) { task.run(in: registry, context: context) }
            case .disabled(let reason):
                Button {
                } label: {
                    Text("\(task.label ?? command.title) — \(reason)")
                }
                .disabled(true)
                .help(reason)
            case nil:
                EmptyView()
            }
        }
    }

    private func action(_ id: String, title: String, symbol: String) -> some View {
        Button {
            CommandRegistry.run(id, registry: registry, context: context)
        } label: {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
        }
        .help(title)
    }

    @ViewBuilder
    private func forWindowCommand(_ id: String) -> some View {
        if let command = registry.command(id) {
            taskButton(FunctionBarTask(.report, command.id))
        }
    }
}

/// Toolbar menus show both icon and title on every macOS release: newer
/// toolbars render icon-only by default, which left title-only menus blank.
struct FunctionBarLabel: View {
    let title: String
    let symbol: String

    var body: some View {
        Label(title, systemImage: symbol)
            .labelStyle(.titleAndIcon)
    }
}

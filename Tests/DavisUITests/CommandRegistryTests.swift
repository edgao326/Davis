import Testing

@testable import DavisUI

private let registry = CommandRegistry.standard

@Test func commandIDsAreUnique() {
    let ids = registry.commands.map { $0.id }
    #expect(Set(ids).count == ids.count)
}

@MainActor
@Test func closedProjectReleasesCommandContextAndRestoresPreviousProject() {
    let previous = DavisDocument(request: .empty)
    CommandRunner.registerContext(for: previous) {
        CommandContext(project: previous.project, workspace: previous.workspace, window: nil)
    }
    defer { CommandRunner.unregisterContext(for: previous) }

    weak var released: DavisDocument?
    do {
        let latest = DavisDocument(request: .empty)
        released = latest
        CommandRunner.registerContext(for: latest) {
            CommandContext(project: latest.project, workspace: latest.workspace, window: nil)
        }
        #expect(CommandRunner.contextProvider()?.project === latest.project)
        CommandRunner.unregisterContext(for: latest)
    }
    #expect(released == nil)
    #expect(CommandRunner.contextProvider()?.project === previous.project)
}

/// Every title and shortcut §16 lists for this part exists in the registry
/// (later-part menus/commands must be absent).
@Test func thisPartCommandsAreRegistered() {
    let expected: [(String, String, String?)] = [
        // id, title, shortcutText
        ("file.new", "New Project", "⌘N"),
        ("file.newTable", "Table", "⌘T"),
        ("file.newMatrix", "Matrix", "⌃⌘M"),
        ("file.newNote", "Note", "⌥⌘N"),
        ("file.newFolder", "Folder", "⇧⌘N"),
        ("file.open", "Open…", "⌘O"),
        ("file.closeTab", "Close Tab", "⌘W"),
        ("file.closeProject", "Close Project", "⇧⌘W"),
        ("file.save", "Save", "⌘S"),
        ("file.duplicateDocument", "Duplicate", nil),
        ("file.renameDocument", "Rename…", nil),
        ("file.moveDocument", "Move To…", nil),
        ("file.revert", "Last Saved", nil),
        ("file.importData", "Import Data…", "⇧⌘I"),
        ("file.importImage", "Import Image as Matrix…", nil),
        ("file.exportCSV", "Table as CSV…", nil),
        ("file.exportLatex", "Table as LaTeX…", nil),
        ("file.exportResults", "Results…", nil),
        ("file.pageSetup", "Page Setup…", nil),
        ("edit.undo", "Undo", "⌘Z"),
        ("edit.redo", "Redo", "⇧⌘Z"),
        ("edit.cut", "Cut", "⌘X"),
        ("edit.copy", "Copy", "⌘C"),
        ("edit.paste", "Paste", "⌘V"),
        ("edit.pasteTransposed", "Paste Transposed", "⌥⌘V"),
        ("edit.delete", "Delete", nil),
        ("edit.selectAll", "Select All", "⌘A"),
        ("edit.duplicate", "Duplicate", "⌘D"),
        ("edit.find", "Find…", "⌘F"),
        ("edit.goToCell", "Go to Cell…", "⌃G"),
        ("view.showSidebar", "Show Sidebar", "⌃⌘S"),
        ("view.showInspector", "Show Inspector", "⌥⌘I"),
        ("view.showPanel", "Show Panel", "⇧⌘Y"),
        ("view.openInSplit", "Open in Split", "⌘\\"),
        ("view.closeSplit", "Close Split", nil),
        ("view.nextTab", "Next Tab", "⌃⇥"),
        ("view.previousTab", "Previous Tab", "⌃⇧⇥"),
        ("view.zoomIn", "Zoom In", "⌘+"),
        ("view.zoomOut", "Zoom Out", "⌘-"),
        ("view.zoomFit", "Zoom to Fit", "⌘0"),
        ("view.showComments", "Show Column Comments", nil),
        ("view.quickActions", "Quick Actions…", "⌘K"),
        ("view.fullScreen", "Enter Full Screen", "⌃⌘F"),
        ("table.addColumn", "Add Column", nil),
        ("table.insertColumnLeft", "Insert Column Left", nil),
        ("table.insertColumnRight", "Insert Column Right", nil),
        ("table.insertRowAbove", "Insert Row Above", nil),
        ("table.insertRowBelow", "Insert Row Below", nil),
        ("table.deleteColumns", "Delete Columns", nil),
        ("table.deleteRows", "Delete Rows", nil),
        ("table.clear", "Clear", nil),
        ("table.editFormula", "Edit Formula…", "⌥⌘="),
        ("table.sortColumns", "Sort Columns…", nil),
        ("table.sortTable", "Sort Table…", nil),
        ("table.mask", "Mask", nil),
        ("table.unmask", "Unmask", nil),
        ("table.clearMasks", "Clear All Masks", nil),
        ("table.dimensions", "Dimensions…", nil),
        ("table.convertToMatrix", "Convert to Matrix", nil),
        ("matrix.dimensions", "Dimensions…", nil),
        ("matrix.coordinates", "Coordinates…", nil),
        ("matrix.editFormula", "Edit Formula…", "⌥⌘="),
        ("matrix.transpose", "Transpose", nil),
        ("matrix.mirrorH", "Mirror Horizontally", nil),
        ("matrix.mirrorV", "Mirror Vertically", nil),
        ("matrix.invert", "Invert", nil),
        ("matrix.determinant", "Determinant", nil),
        ("matrix.showAsImage", "Show as Image", nil),
        ("matrix.convertToTable", "Convert to Table", nil),
        ("window.minimize", "Minimize", "⌘M"),
        ("window.zoom", "Zoom", nil),
        ("window.welcome", "Welcome to Davis", "⇧⌘1"),
        ("help.shortcuts", "Keyboard Shortcuts", nil),
        ("help.manual", "Operation Manual", nil),
        ("analysis.quickFit.linear", "Linear", "⇧⌘L"),
        ("analysis.quickFit.poly", "Polynomial…", nil),
        ("analysis.quickFit.expDecay", "Exponential Decay (1st Order)", nil),
        ("analysis.quickFit.expDecay2", "Exponential Decay (2nd Order)", nil),
        ("analysis.quickFit.expDecay3", "Exponential Decay (3rd Order)", nil),
        ("analysis.quickFit.expGrowth", "Exponential Growth", nil),
        ("analysis.quickFit.boltzmann", "Boltzmann (Sigmoidal)", nil),
        ("analysis.quickFit.gauss", "Gaussian", nil),
        ("analysis.quickFit.gaussAmp", "Gaussian (Amplitude)", nil),
        ("analysis.quickFit.lorentz", "Lorentzian", nil),
        ("analysis.fit.multipeak", "Multi-Peak Fit…", nil),
        ("analysis.fit.wizard", "Fit Wizard…", nil),
        ("analysis.fit.custom", "Custom Fit…", "⇧⌘F"),
    ]
    for (id, title, shortcut) in expected {
        guard let command = registry.command(id) else {
            Issue.record("missing command \(id) (\(title))")
            continue
        }
        #expect(command.title == title, Comment(rawValue: id))
        if let shortcut {
            #expect(command.shortcutText == shortcut, Comment(rawValue: id))
        }
    }
}

@Test func submenuItemsAreRegistered() {
    // Role/Type/Fill/Normalize/Open Recent/Revert To submenu children.
    let submenus = [
        "table.role.x", "table.role.y", "table.role.z", "table.role.xErr",
        "table.role.yErr", "table.role.label", "table.role.none",
        "table.type.numeric", "table.type.text", "table.type.date",
        "table.fillRowNumbers", "table.fillRandom",
        "table.normalizeColumns", "table.normalizeSelection",
        "file.noRecent",
    ]
    for id in submenus {
        #expect(registry.command(id) != nil, Comment(rawValue: id))
    }
}

@Test func laterPartCommandsAreAbsent() {
    let bannedMenus = ["Script", "Tools"]
    for command in registry.commands {
        #expect(
            !bannedMenus.contains(command.topMenu),
            Comment(rawValue: command.id))
    }
}

@Test func menuPathsAreKnown() {
    let menus = ["File", "Edit", "View", "Table", "Matrix", "Plot", "Figure", "Analysis", "Statistics", "Window", "Help"]
    for command in registry.commands {
        #expect(
            menus.contains(command.topMenu),
            Comment(rawValue: command.id))
        #expect(command.submenus.count <= 1, Comment(rawValue: command.id))
    }
}

@Test func disabledCommandsCarryReasons() {
    // Registry invariant: an availability closure exists for every command,
    // and a disabled result other than "" must read as a sentence.
    let context = CommandContext(
        project: ProjectModel(), workspace: WorkspaceModel(), window: nil)
    for command in registry.commands {
        let availability = command.isEnabled(context)
        if case .disabled(let reason) = availability {
            #expect(
                reason.isEmpty || reason.hasSuffix("."),
                Comment(rawValue: command.id))
        }
    }
}

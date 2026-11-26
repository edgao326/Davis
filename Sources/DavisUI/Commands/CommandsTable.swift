import AppKit
import DavisCore
import SwiftUI

extension CommandDefinitions {
    // MARK: - Table

    /// Selected column indexes of the focused table editor.
    static func selectedColumns(_ ctx: CommandContext) -> [Int] {
        guard let id = activeTable(ctx), let table = ctx.state.tables[id],
            let selection = ctx.workspace.tableSelection
        else { return [] }
        return selection.columnSet(limit: table.columns.count).sorted()
    }

    /// Selected row indexes grouped into contiguous ranges.
    static func selectedRowRanges(_ ctx: CommandContext) -> [Range<Int>] {
        guard let id = activeTable(ctx), let table = ctx.state.tables[id],
            let selection = ctx.workspace.tableSelection
        else { return [] }
        var ranges: [Range<Int>] = []
        for row in selection.rowSet(limit: table.rowCount).sorted() {
            if let last = ranges.last, last.upperBound == row {
                ranges[ranges.count - 1] = last.lowerBound..<(row + 1)
            } else {
                ranges.append(row..<(row + 1))
            }
        }
        return ranges
    }

    /// Performs `edit` on every selected column of the active table.
    static func forEachColumn(
        _ ctx: CommandContext, action: String,
        edit: (inout ProjectState, UUID, Int) throws -> Void
    ) {
        guard let id = activeTable(ctx) else { return }
        let columns = selectedColumns(ctx)
        _ = ctx.project.perform(action) { state in
            for column in columns { try edit(&state, id, column) }
        }
    }

    static func tableCommands(into r: CommandRegistry) {
        r.register(
            AppCommand(
                id: "table.addColumn", title: String(localized: "Add Column"),
                menuPath: ["Table"], symbol: "plus.rectangle.on.rectangle",
                isEnabled: { ctx in activeTable(ctx) != nil ? .enabled : needsTable },
                run: { ctx in
                    guard let id = activeTable(ctx) else { return }
                    _ = ctx.project.perform(String(localized: "Add Column")) { state in
                        _ = try state.addColumn(table: id)
                    }
                }))
        r.register(
            AppCommand(
                id: "table.insertColumnLeft",
                title: String(localized: "Insert Column Left"),
                menuPath: ["Table"], section: 1,
                isEnabled: { ctx in
                    !selectedColumns(ctx).isEmpty
                        ? .enabled : needsColumns("insert before")
                },
                run: { ctx in
                    guard let id = activeTable(ctx),
                        let first = selectedColumns(ctx).min()
                    else { return }
                    _ = ctx.project.perform(String(localized: "Insert Column")) { state in
                        _ = try state.insertColumn(table: id, at: first)
                    }
                }))
        r.register(
            AppCommand(
                id: "table.insertColumnRight",
                title: String(localized: "Insert Column Right"),
                menuPath: ["Table"], section: 1,
                isEnabled: { ctx in
                    !selectedColumns(ctx).isEmpty
                        ? .enabled : needsColumns("insert after")
                },
                run: { ctx in
                    guard let id = activeTable(ctx),
                        let last = selectedColumns(ctx).max()
                    else { return }
                    _ = ctx.project.perform(String(localized: "Insert Column")) { state in
                        _ = try state.insertColumn(table: id, at: last + 1)
                    }
                }))
        for (id, title, offset) in [
            ("table.insertRowAbove", "Insert Row Above", 0),
            ("table.insertRowBelow", "Insert Row Below", 1),
        ] {
            r.register(
                AppCommand(
                    id: id, title: String(localized: .init(stringLiteral: title)),
                    menuPath: ["Table"], section: 1,
                    isEnabled: { ctx in
                        !selectedRowRanges(ctx).isEmpty
                            ? .enabled
                            : .disabled(String(localized: "Select a row to insert at."))
                    },
                    run: { ctx in
                        guard let id = activeTable(ctx),
                            let rows = selectedRowRanges(ctx).last
                        else { return }
                        let at = offset == 0 ? rows.lowerBound : rows.upperBound
                        _ = ctx.project.perform(String(localized: "Insert Row")) { state in
                            try state.insertRows(table: id, at: at, count: 1)
                        }
                    }))
        }
        r.register(
            AppCommand(
                id: "table.deleteColumns", title: String(localized: "Delete Columns"),
                menuPath: ["Table"], section: 1,
                isEnabled: { ctx in
                    !selectedColumns(ctx).isEmpty
                        ? .enabled : needsColumns("delete")
                },
                run: { ctx in
                    guard let id = activeTable(ctx) else { return }
                    let columns = selectedColumns(ctx)
                    _ = ctx.project.perform(String(localized: "Delete Columns")) { state in
                        try state.removeColumns(table: id, columns: columns)
                    }
                }))
        r.register(
            AppCommand(
                id: "table.deleteRows", title: String(localized: "Delete Rows"),
                menuPath: ["Table"], section: 1,
                isEnabled: { ctx in
                    !selectedRowRanges(ctx).isEmpty
                        ? .enabled
                        : .disabled(String(localized: "Select rows to delete."))
                },
                run: { ctx in
                    guard let id = activeTable(ctx) else { return }
                    let ranges = selectedRowRanges(ctx)
                    _ = ctx.project.perform(String(localized: "Delete Rows")) { state in
                        for range in ranges.sorted(by: { $0.lowerBound > $1.lowerBound }) {
                            try state.removeRows(table: id, rows: range)
                        }
                    }
                }))
        r.register(
            AppCommand(
                id: "table.clear", title: String(localized: "Clear"),
                menuPath: ["Table"], section: 1,
                isEnabled: { ctx in
                    ctx.workspace.tableSelection != nil
                        ? .enabled : needsCells("clear")
                },
                run: { ctx in
                    guard let id = activeTable(ctx),
                        let table = ctx.state.tables[id],
                        let selection = ctx.workspace.tableSelection
                    else { return }
                    let columns = Array(
                        selection.columnSet(limit: table.columns.count))
                    let rows = selection.rowSet(limit: table.rowCount)
                    guard let lo = rows.min(), let hi = rows.max() else { return }
                    _ = ctx.project.perform(String(localized: "Clear")) { state in
                        try state.clear(
                            table: id, rows: lo..<(hi + 1), columns: columns)
                    }
                }))
        // Role ▸
        for (idSuffix, title, role) in [
            ("x", "X", ColumnRole.x), ("y", "Y", ColumnRole.y),
            ("z", "Z", ColumnRole.z), ("xErr", "xErr", ColumnRole.xError),
            ("yErr", "yErr", ColumnRole.yError), ("label", "Lbl", ColumnRole.label),
            ("none", "–", ColumnRole.none),
        ] {
            r.register(
                AppCommand(
                    id: "table.role.\(idSuffix)",
                    title: String(localized: .init(stringLiteral: title)),
                    menuPath: ["Table", "Role"], section: 2,
                    isEnabled: { ctx in
                        !selectedColumns(ctx).isEmpty
                            ? .enabled : needsColumns("set the role")
                    },
                    run: { ctx in
                        forEachColumn(ctx, action: String(localized: "Set Role")) {
                            try $0.setColumnRole(table: $1, column: $2, role: role)
                        }
                    }))
        }
        // Type ▸
        for (idSuffix, title, type) in [
            ("numeric", "Numeric", "number"), ("text", "Text", "text"),
            ("date", "Date & Time", "date"),
        ] {
            r.register(
                AppCommand(
                    id: "table.type.\(idSuffix)",
                    title: String(localized: .init(stringLiteral: title)),
                    menuPath: ["Table", "Type"], section: 2,
                    isEnabled: { ctx in
                        !selectedColumns(ctx).isEmpty
                            ? .enabled : needsColumns("set the type")
                    },
                    run: { ctx in
                        forEachColumn(ctx, action: String(localized: "Set Type")) {
                            try $0.setColumnType(table: $1, column: $2, type: type)
                        }
                    }))
        }
        // Fill ▸
        for (idSuffix, title, kind) in [
            ("rowNumbers", "Row Numbers", ProjectState.FillKind.rowNumbers),
            ("random", "Random Values", ProjectState.FillKind.random(seed: 1)),
        ] {
            r.register(
                AppCommand(
                    id: "table.fill\(idSuffix.prefix(1).uppercased() + idSuffix.dropFirst())",
                    title: String(localized: .init(stringLiteral: title)),
                    menuPath: ["Table", "Fill"], section: 3,
                    displayTitle: "Fill with \(title)",
                    isEnabled: { ctx in
                        !selectedColumns(ctx).isEmpty
                            ? .enabled : needsColumns("fill")
                    },
                    run: { ctx in
                        forEachColumn(ctx, action: String(localized: "Fill")) {
                            try $0.fill(table: $1, columns: [$2], with: kind)
                        }
                    }))
        }
        r.register(
            AppCommand(
                id: "table.editFormula", title: String(localized: "Edit Formula…"),
                menuPath: ["Table"],
                shortcut: .init("=", modifiers: [.command, .option]),
                shortcutText: "⌥⌘=", section: 3,
                isEnabled: { ctx in
                    ctx.workspace.tableActions != nil ? .enabled : needsTable
                },
                run: { ctx in
                    let column = ctx.workspace.tableSelection?.activeCell?.column ?? 0
                    ctx.workspace.tableActions?.editFormula(column)
                }))
        r.register(
            AppCommand(
                id: "table.sortColumns", title: String(localized: "Sort Columns…"),
                menuPath: ["Table"], section: 4,
                isEnabled: { ctx in
                    !selectedColumns(ctx).isEmpty
                        ? .enabled : needsColumns("sort")
                },
                run: { ctx in ctx.workspace.sheetRequest = .sort }))
        r.register(
            AppCommand(
                id: "table.sortTable", title: String(localized: "Sort Table…"),
                menuPath: ["Table"],
                isEnabled: { ctx in activeTable(ctx) != nil ? .enabled : needsTable },
                run: { ctx in ctx.workspace.sheetRequest = .sort }))
        for (idSuffix, title) in [
            ("columns", "Columns"), ("selection", "Selection"),
        ] {
            r.register(
                AppCommand(
                    id: "table.normalize\(idSuffix.prefix(1).uppercased() + idSuffix.dropFirst())",
                    title: String(localized: .init(stringLiteral: title)),
                    menuPath: ["Table", "Normalize"], section: 5,
                    isEnabled: { ctx in
                        !selectedColumns(ctx).isEmpty
                            ? .enabled : needsColumns("normalize")
                    },
                    run: { ctx in
                        forEachColumn(ctx, action: String(localized: "Normalize")) {
                            try $0.normalize(table: $1, columns: [$2])
                        }
                    }))
        }
        for (id, title, mask) in [
            ("table.mask", "Mask", true), ("table.unmask", "Unmask", false),
        ] {
            r.register(
                AppCommand(
                    id: id, title: String(localized: .init(stringLiteral: title)),
                    menuPath: ["Table"], section: 6,
                    isEnabled: { ctx in
                        ctx.workspace.tableSelection != nil
                            ? .enabled : needsCells(mask ? "mask" : "unmask")
                    },
                    run: { ctx in
                        guard let id = activeTable(ctx) else { return }
                        let columns = selectedColumns(ctx)
                        let ranges = selectedRowRanges(ctx)
                        _ = ctx.project.perform(
                            String(localized: mask ? "Mask" : "Unmask")
                        ) { state in
                            for column in columns {
                                for rows in ranges {
                                    if mask {
                                        try state.mask(table: id, column: column, rows: rows)
                                    } else {
                                        try state.unmask(table: id, column: column, rows: rows)
                                    }
                                }
                            }
                        }
                    }))
        }
        r.register(
            AppCommand(
                id: "table.clearMasks", title: String(localized: "Clear All Masks"),
                menuPath: ["Table"], section: 6,
                isEnabled: { ctx in activeTable(ctx) != nil ? .enabled : needsTable },
                run: { ctx in
                    guard let id = activeTable(ctx),
                        let table = ctx.state.tables[id]
                    else { return }
                    let count = table.columns.count
                    _ = ctx.project.perform(String(localized: "Clear All Masks")) { state in
                        for column in 0..<count {
                            try state.clearMasks(table: id, column: column)
                        }
                    }
                }))
        r.register(
            AppCommand(
                id: "table.dimensions", title: String(localized: "Dimensions…"),
                menuPath: ["Table"], section: 7,
                isEnabled: { ctx in activeTable(ctx) != nil ? .enabled : needsTable },
                run: { ctx in ctx.workspace.sheetRequest = .dimensions }))
        // Statistics ▸ (context menus; creates a derivation and opens its
        // output table beside the source when the window is wide enough).
        for (idSuffix, title, kind) in [
            ("statisticsColumns", "Column Statistics", StatisticsKind.columns),
            ("statisticsRows", "Row Statistics", StatisticsKind.rows),
        ] {
            r.register(
                AppCommand(
                    id: "table.\(idSuffix)",
                    title: String(localized: .init(stringLiteral: title)),
                    menuPath: ["Table", "Statistics"],
                    unlisted: true,
                    isEnabled: { ctx in activeTable(ctx) != nil ? .enabled : needsTable },
                    run: { ctx in
                        guard let id = activeTable(ctx) else { return }
                        var output: UUID?
                        _ = ctx.project.perform(
                            String(localized: .init(stringLiteral: title))
                        ) { state in
                            guard let table = state.tables[id] else { return }
                            var columns = selectedColumns(ctx).map {
                                table.columns[$0].id
                            }
                            if columns.isEmpty || kind == .rows {
                                columns = table.columns.map { $0.id }
                            }
                            let derivation = try state.addDerivation(
                                name: String(localized: .init(stringLiteral: title)),
                                spec: .statistics(
                                    StatisticsSpec(
                                        table: id, columns: columns, kind: kind)))
                            output = state.derivations[derivation]?.output.table
                        }
                        if let output {
                            if (ctx.window?.frame.width ?? 0) >= 1100 {
                                ctx.workspace.openInSplit(
                                    .table(output), state: ctx.state)
                            } else {
                                ctx.workspace.open(.table(output), state: ctx.state)
                            }
                        }
                    }))
        }
        r.register(
            AppCommand(
                id: "table.convertToMatrix", title: String(localized: "Convert to Matrix"),
                menuPath: ["Table"],
                isEnabled: { ctx in activeTable(ctx) != nil ? .enabled : needsTable },
                run: { ctx in
                    guard let id = activeTable(ctx) else { return }
                    var matrixID = UUID()
                    _ = ctx.project.perform(String(localized: "Convert to Matrix")) { state in
                        matrixID = try state.tableToMatrix(table: id)
                    }
                    ctx.workspace.pruneTabs(state: ctx.state)
                    ctx.workspace.open(.matrix(matrixID), state: ctx.state)
                }))
    }
}

import Foundation

extension ProjectState {
    /// Keeps column series in step with a table's roles after a role or
    /// error-link change. A series whose Y column became an X or error column
    /// is removed; X and error columns that followed the old roles follow the
    /// new ones, while explicitly chosen columns are kept. Axis titles still
    /// at their defaults follow the new first series.
    mutating func syncSeriesToRoles(table id: UUID, before old: Table) {
        guard let new = tables[id] else { return }
        for (figureID, var figure) in figures {
            var changed = false
            for li in figure.layers.indices {
                var kept: [Series] = []
                for var series in figure.layers[li].series {
                    if let synced = Self.synced(series, table: id, old: old, new: new) {
                        if synced != series { changed = true }
                        series = synced
                        kept.append(series)
                    } else {
                        changed = true
                    }
                }
                let oldFirst = figure.layers[li].series.first
                figure.layers[li].series = kept
                if let oldFirst, let newFirst = kept.first {
                    let before = PlotFactory.defaultAxisTitles(of: oldFirst, in: old)
                    let after = PlotFactory.defaultAxisTitles(of: newFirst, in: new)
                    var layer = figure.layers[li]
                    if let b = before.bottom, let a = after.bottom, layer.bottom.title == b {
                        layer.bottom.title = a
                    }
                    if let b = before.left, let a = after.left, layer.left.title == b {
                        layer.left.title = a
                    }
                    if layer != figure.layers[li] {
                        figure.layers[li] = layer
                        changed = true
                    }
                }
            }
            if changed {
                figure.revision += 1
                figures[figureID] = figure
            }
        }
    }

    /// The series re-mapped to the new roles, or nil when it no longer has a
    /// plottable Y column.
    private static func synced(_ series: Series, table id: UUID, old: Table, new: Table) -> Series? {
        guard series.explicitColumnBindings != true,
            case .columns(let tid, let x, let y, let xError, let yError, let extra) = series.source,
            tid == id,
            let oldIndex = old.columns.firstIndex(where: { $0.id == y }),
            let newIndex = new.columns.firstIndex(where: { $0.id == y })
        else { return series }
        let role = new.columns[newIndex].role
        if role == .x || role == .xError || role == .yError { return nil }
        let oldErrors = PlotFactory.errorColumns(for: oldIndex, in: old)
        let newErrors = PlotFactory.errorColumns(for: newIndex, in: new)
        let newX = x == PlotFactory.xColumn(for: oldIndex, in: old)?.id
            ? PlotFactory.xColumn(for: newIndex, in: new)?.id : x
        let newXError = xError == oldErrors.x?.id ? newErrors.x?.id : xError
        let newYError = yError == oldErrors.y?.id ? newErrors.y?.id : yError
        var result = series
        result.source = .columns(
            table: tid, x: newX, y: y, xError: newXError, yError: newYError, extra: extra)
        let hadErrors = xError != nil || yError != nil
        let hasErrors = newXError != nil || newYError != nil
        if !hadErrors && hasErrors {
            result.style.errorBars.plus = true
            result.style.errorBars.minus = true
        }
        return result
    }
}

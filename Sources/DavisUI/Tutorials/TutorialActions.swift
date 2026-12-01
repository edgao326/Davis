import DavisCore
import DavisIO
import DavisNumerics
import Foundation

/// "Do It for Me" actions for tutorial steps. Every action wraps its model edits
/// in a single `project.perform(stepTitle)` so Cmd+Z undoes the step cleanly.
public enum TutorialActions {
    public static let knownActions: Set<String> = Set([
        "createTable",
        "enterS01Data",
        "plotScatter",
        "setAxisTitles",
        "setFigureTitle",
        "exportFigure",
        "importDecayEuropean",
        "plotLineSymbol",
        "createSincFunction",
        "create300RowTable",
        "setXFormula",
        "setYFormula",
        "plotLine",
        "plotScatterWithErrors",
        "fitPoly2",
        "enableYErrorWeighting",
        "runFFT",
        "runLowPass10Hz",
        "runSavitzkyGolay",
        "setSingleColumnSize",
        "setBoxedTheme",
    ]).union(labActions)

    @discardableResult
    public static func perform(
        _ name: String,
        stepTitle: String,
        project: ProjectModel,
        workspace: WorkspaceModel,
        events: inout SessionEvents
    ) -> Bool {
        switch name {
        case "createTable":
            var tid = UUID()
            _ = project.perform(stepTitle) { state in
                tid = try state.addTable(name: "Table1")
            }
            workspace.open(.table(tid), state: project.state)
            return true

        case "enterS01Data":
            let s01 = ReferenceData.S01()
            var tid = project.state.tables.values.first?.id
            _ = project.perform(stepTitle) { state in
                let id: UUID
                if let existing = tid { id = existing } else { id = try state.addTable(name: "Table1") }
                tid = id
                state.tables[id]?.rowCount = s01.x.count
                state.tables[id]?.columns[0].values = .number(s01.x)
                state.tables[id]?.columns[1].values = .number(s01.y)
            }
            if let tid { workspace.open(.table(tid), state: project.state) }
            return true

        case "plotScatter":
            return plotFirstTable(kind: .scatter, stepTitle: stepTitle, project: project, workspace: workspace)

        case "plotLineSymbol":
            return plotFirstTable(kind: .lineSymbol, stepTitle: stepTitle, project: project, workspace: workspace)

        case "plotLine":
            return plotFirstTable(kind: .line, stepTitle: stepTitle, project: project, workspace: workspace)

        case "plotScatterWithErrors":
            return plotFirstTable(
                kind: .scatter, stepTitle: stepTitle, project: project, workspace: workspace,
                includeAllCols: true)

        case "setAxisTitles":
            guard let fid = project.state.figures.keys.first else { return false }
            _ = project.perform(stepTitle) { state in
                state.figures[fid]?.layers[0].bottom.title = "X values"
                state.figures[fid]?.layers[0].left.title = "Y values"
            }
            return true

        case "setFigureTitle":
            guard let fid = project.state.figures.keys.first else { return false }
            _ = project.perform(stepTitle) { state in
                state.figures[fid]?.layers[0].title = "Simple 2D plot"
            }
            return true

        case "exportFigure":
            events.exportedFigure = true
            return true

        case "importDecayEuropean":
            guard let url = SampleCatalog.sampleDataURL(named: "decay-european.csv"),
                let raw = try? Data(contentsOf: url)
            else { return false }
            let options = TextImportOptions()
            guard let imported = try? TextImporter.read(raw, options: options) else {
                return false
            }
            var tid = UUID()
            _ = project.perform(stepTitle) { state in
                let table = Table(
                    id: UUID(), name: "decay-european",
                    columns: imported.columns.map(\.column), rowCount: imported.rowCount)
                tid = table.id
                state.tables[tid] = table
                state.folders[state.rootFolder]?.children.append(.table(tid))
            }
            events.importedTable = true
            workspace.open(.table(tid), state: project.state)
            return true

        case "createSincFunction":
            var fid = UUID()
            _ = project.perform(stepTitle) { state in
                var fig = Figure(id: UUID(), name: "sin(x)/x", theme: .modern)
                fig.layers[0].title = "sin(x)/x"
                fig.layers[0].series.append(
                    Series(
                        id: UUID(), label: "sin(x)/x", kind: .line,
                        source: .function(.cartesian(expression: "sin(x)/x", from: -20, to: 20, points: 400))))
                fid = fig.id
                state.figures[fid] = fig
                state.folders[state.rootFolder]?.children.append(.figure(fid))
            }
            workspace.open(.figure(fid), state: project.state)
            return true

        case "create300RowTable":
            var tid = UUID()
            _ = project.perform(stepTitle) { state in
                tid = try state.addTable(name: "FunctionData", rows: 300, columns: 2)
            }
            workspace.open(.table(tid), state: project.state)
            return true

        case "setXFormula":
            guard let tbl = project.state.tables.values.first(where: { $0.rowCount >= 300 })
                ?? project.state.tables.values.first,
                let c0 = tbl.columns.first
            else { return false }
            _ = project.perform(stepTitle) { state in
                try state.setColumnName(table: tbl.id, column: 0, name: "x")
                _ = try state.addDerivation(
                    name: "Formula x",
                    spec: .columnFormula(
                        ColumnFormulaSpec(table: tbl.id, column: c0.id, expression: "(i-150)/7.5")))
            }
            return true

        case "setYFormula":
            guard let tbl = project.state.tables.values.first(where: { $0.rowCount >= 300 })
                ?? project.state.tables.values.first,
                tbl.columns.count >= 2
            else { return false }
            let c1 = tbl.columns[1]
            _ = project.perform(stepTitle) { state in
                try state.setColumnName(table: tbl.id, column: 1, name: "y")
                _ = try state.addDerivation(
                    name: "Formula y",
                    spec: .columnFormula(
                        ColumnFormulaSpec(table: tbl.id, column: c1.id, expression: "sin(x)/x")))
            }
            return true

        case "fitPoly2":
            guard let tbl = project.state.tables.values.first, tbl.columns.count >= 2 else { return false }
            _ = project.perform(stepTitle) { state in
                let range = DataRange(table: tbl.id, x: tbl.columns[0].id, y: tbl.columns[1].id)
                _ = try state.addDerivation(
                    name: "Quadratic fit",
                    spec: .fit(FitSpec(input: range, model: .polynomial(order: 2))))
            }
            return true

        case "enableYErrorWeighting":
            guard let tbl = project.state.tables.values.first(where: {
                    $0.columns.contains { $0.role == .yError }
                }),
                let yErr = tbl.columns.first(where: { $0.role == .yError }),
                let deriv = project.state.derivations.values.first(where: {
                    if case .fit = $0.spec { return true }
                    return false
                }),
                case .fit(var spec) = deriv.spec
            else { return false }
            spec.weighting = .column(yErr.id)
            _ = project.perform(stepTitle) { state in
                try state.updateDerivation(deriv.id, spec: .fit(spec))
            }
            return true

        case "runFFT":
            guard let tbl = project.state.tables.values.first, tbl.columns.count >= 2 else { return false }
            _ = project.perform(stepTitle) { state in
                let dt: Double
                if case .number(let xs) = tbl.columns[0].values, xs.count >= 2 {
                    dt = xs[1] - xs[0]
                } else {
                    dt = 1.0 / 250.0
                }
                _ = try state.addDerivation(
                    name: "FFT",
                    spec: .fft(FFTSpec(table: tbl.id, real: tbl.columns[1].id, x: tbl.columns[0].id, interval: dt)))
            }
            return true

        case "runLowPass10Hz":
            guard let tbl = project.state.tables.values.first, tbl.columns.count >= 2 else { return false }
            _ = project.perform(stepTitle) { state in
                let range = DataRange(table: tbl.id, x: tbl.columns[0].id, y: tbl.columns[1].id)
                _ = try state.addDerivation(
                    name: "Low-pass 10 Hz",
                    spec: .fftFilter(FFTFilterSpec(input: range, kind: .low, f1: 10, keepDC: true)))
            }
            return true

        case "runSavitzkyGolay":
            guard let tbl = project.state.tables.values.first, tbl.columns.count >= 2 else { return false }
            _ = project.perform(stepTitle) { state in
                let range = DataRange(table: tbl.id, x: tbl.columns[0].id, y: tbl.columns[1].id)
                _ = try state.addDerivation(
                    name: "Savitzky-Golay",
                    spec: .smooth(SmoothSpec(input: range, method: .savitzkyGolay(left: 5, right: 5, order: 3))))
            }
            return true

        case "setSingleColumnSize":
            guard let fid = project.state.figures.keys.first else { return false }
            _ = project.perform(stepTitle) { state in
                let preset = FigureSizePreset.singleColumn
                state.figures[fid]?.width = preset.width
                state.figures[fid]?.height = preset.height
                state.figures[fid]?.baseFontSize = preset.baseFontSize
            }
            return true

        case "setBoxedTheme":
            guard let fid = project.state.figures.keys.first else { return false }
            _ = project.perform(stepTitle) { state in
                try state.applyTheme(figure: fid, theme: .boxed)
            }
            return true

        default:
            return performLab(name, stepTitle: stepTitle, project: project, workspace: workspace, events: &events)
        }
    }

    private static func plotFirstTable(
        kind: SeriesKind,
        stepTitle: String,
        project: ProjectModel,
        workspace: WorkspaceModel,
        includeAllCols: Bool = false
    ) -> Bool {
        guard let tbl = project.state.tables.values.first(where: { $0.columns.count >= 2 }) else {
            return false
        }
        let cols: [UUID]
        if includeAllCols {
            cols = tbl.columns.map(\.id)
        } else {
            cols = [tbl.columns[1].id]
        }
        var fid = UUID()
        _ = project.perform(stepTitle) { state in
            var fig = PlotFactory.figure(kind: kind, table: tbl, columns: cols, theme: .modern)
            fig.name = "Graph1"
            fid = fig.id
            state.figures[fid] = fig
            state.folders[state.rootFolder]?.children.append(.figure(fid))
        }
        workspace.open(.figure(fid), state: project.state)
        return true
    }
}

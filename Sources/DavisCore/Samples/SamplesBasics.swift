import DavisNumerics
import Foundation

extension SampleBuilder {
    static func buildFirstPlot() -> (ProjectState, WorkspaceState, UInt64) {
        let s = ReferenceData.S01()
        var state = ProjectState()
        let tid = (try? state.addTable(name: "Table1", rows: s.x.count, columns: 2)) ?? UUID()
        state.tables[tid]?.columns[0].name = "x"
        state.tables[tid]?.columns[0].role = .x
        state.tables[tid]?.columns[0].values = .number(s.x)
        state.tables[tid]?.columns[1].name = "y"
        state.tables[tid]?.columns[1].role = .y
        state.tables[tid]?.columns[1].values = .number(s.y)

        let tbl = state.tables[tid]!
        var fig = PlotFactory.figure(kind: .scatter, table: tbl, columns: [tbl.columns[1].id])
        fig.name = "Simple 2D plot"
        fig.layers[0].title = "Simple 2D plot"
        fig.layers[0].bottom.title = "X values"
        fig.layers[0].left.title = "Y values"
        let fid = insertFigure(&state, fig)

        let nid = addAboutNote(
            &state,
            text: """
                This sample shows seven (x, y) pairs in a table and a scatter figure built from them.

                It was made by selecting the y column in Table1 and choosing Plot ▸ Scatter, then titling the figure and both axes.

                Try editing a cell in Table1 to watch the plotted point move, or switch the series style in the Format inspector.
                """)
        return (state, splitWorkspace(noteID: nid, figureID: fid), 101)
    }

    static func buildTwoYAxes(tableOnly: Bool) -> (ProjectState, WorkspaceState, UInt64) {
        let s = ReferenceData.S02()
        var state = ProjectState()
        let rowCount = s.x1.count
        let tid = (try? state.addTable(name: "Table1", rows: rowCount, columns: 4)) ?? UUID()
        state.tables[tid]?.columns[0].name = "X1"
        state.tables[tid]?.columns[0].role = .x
        state.tables[tid]?.columns[0].values = .number(s.x1)
        state.tables[tid]?.columns[1].name = "Y1"
        state.tables[tid]?.columns[1].role = .y
        state.tables[tid]?.columns[1].values = .number(s.y1)
        state.tables[tid]?.columns[2].name = "X2"
        state.tables[tid]?.columns[2].role = .x
        state.tables[tid]?.columns[2].values = ProjectState.resized(.number(s.x2), count: rowCount)
        state.tables[tid]?.columns[3].name = "Y2"
        state.tables[tid]?.columns[3].role = .y
        state.tables[tid]?.columns[3].values = ProjectState.resized(.number(s.y2), count: rowCount)

        if tableOnly {
            return (state, singleTableWorkspace(tableID: tid), 1102)
        }

        let tbl = state.tables[tid]!
        var fig = Figure(id: UUID(), name: "Two Y Axes")
        fig.layers[0].bottom.title = "X1"
        fig.layers[0].left.title = "Y1"
        fig.layers[0].top.visible = true
        fig.layers[0].top.title = "X2"
        fig.layers[0].right.visible = true
        fig.layers[0].right.title = "Y2"

        var s1 = Series(
            id: UUID(), label: "Y1", kind: .lineSymbol,
            source: .columns(
                table: tid, x: tbl.columns[0].id, y: tbl.columns[1].id,
                xError: nil, yError: nil, extra: []))
        s1.xAxis = .bottom
        s1.yAxis = .left
        setSeriesColor(&s1, FigureTheme.plain.seriesColors[0])

        var s2 = Series(
            id: UUID(), label: "Y2", kind: .lineSymbol,
            source: .columns(
                table: tid, x: tbl.columns[2].id, y: tbl.columns[3].id,
                xError: nil, yError: nil, extra: []))
        s2.xAxis = .top
        s2.yAxis = .right
        setSeriesColor(&s2, FigureTheme.plain.seriesColors[1])
        s2.style.symbol.shape = .square

        fig.layers[0].series = [s1, s2]
        let fid = insertFigure(&state, fig)

        let nid = addAboutNote(
            &state,
            text: """
                This sample plots two series with different scales on one layer: Y1 against the bottom and left axes, and Y2 against the top and right axes.

                It was made from Table1 (with roles X, Y, X, Y) by enabling the top and right axes in the Axes inspector and assigning the second series to them.

                Try switching the figure size preset to Single column (89 mm) or switching the theme to Boxed in the Figure inspector.
                """)
        return (state, splitWorkspace(noteID: nid, figureID: fid), 102)
    }

    static func buildFitErrorBars(tableOnly: Bool) -> (ProjectState, WorkspaceState, UInt64) {
        let s = ReferenceData.S03()
        var state = ProjectState()
        let tid = (try? state.addTable(name: "S03", rows: s.x.count, columns: 4)) ?? UUID()
        state.tables[tid]?.columns[0].name = "x"
        state.tables[tid]?.columns[0].role = .x
        state.tables[tid]?.columns[0].values = .number(s.x)
        state.tables[tid]?.columns[1].name = "y"
        state.tables[tid]?.columns[1].role = .y
        state.tables[tid]?.columns[1].values = .number(s.y)
        state.tables[tid]?.columns[2].name = "dx"
        state.tables[tid]?.columns[2].role = .xError
        state.tables[tid]?.columns[2].values = .number(s.xError ?? [])
        state.tables[tid]?.columns[3].name = "dy"
        state.tables[tid]?.columns[3].role = .yError
        state.tables[tid]?.columns[3].values = .number(s.yError ?? [])

        if tableOnly {
            return (state, singleTableWorkspace(tableID: tid), 1103)
        }

        let tbl = state.tables[tid]!
        var fig = PlotFactory.figure(kind: .scatter, table: tbl, columns: [tbl.columns[1].id])
        fig.name = "Fit with Error Bars"
        fig.layers[0].bottom.title = "x"
        fig.layers[0].left.title = "y"

        let range = DataRange(
            table: tid, x: tbl.columns[0].id, y: tbl.columns[1].id, yError: tbl.columns[3].id)
        let fitSpec = FitSpec(input: range, model: .polynomial(order: 2))
        if let did = try? state.addDerivation(name: "Polynomial fit (order 2)", spec: .fit(fitSpec)) {
            DerivationEngine.update(&state)
            if let d = state.derivations[did], d.output.columns.count >= 2 {
                var fitSeries = Series(
                    id: UUID(), label: "Quadratic fit", kind: .line,
                    source: .columns(
                        table: d.output.table, x: d.output.columns[0], y: d.output.columns[1],
                        xError: nil, yError: nil, extra: []))
                setSeriesColor(&fitSeries, FigureTheme.plain.ink)
                fitSeries.style.line.width = 1.25
                fig.layers[0].series.append(fitSeries)
            }
        }
        let fid = insertFigure(&state, fig)

        let nid = addAboutNote(
            &state,
            text: """
                This sample shows nine measurements with X and Y error bars fitted by a live second-order polynomial.

                It was made by selecting y in S03, choosing Plot ▸ Scatter, and running Analysis ▸ Quick Fit ▸ Polynomial with order 2.

                Try switching Weighting to Y error bars in the Analysis tab, or edit a value in S03 and watch the curve and result card update.
                """)
        return (state, splitWorkspace(noteID: nid, figureID: fid), 103)
    }

    static func buildFunctionPlots() -> (ProjectState, WorkspaceState, UInt64) {
        var state = ProjectState()

        // 1. Cartesian sin(x)/x on -20..20
        var f1 = Figure(id: UUID(), name: "Sinc function")
        f1.layers[0].title = "sin(x) / x"
        f1.layers[0].bottom.title = "x"
        f1.layers[0].left.title = "y"
        var s1 = Series(
            id: UUID(), label: "sin(x)/x", kind: .line,
            source: .function(.cartesian(expression: "sin(x)/x", from: -20, to: 20, points: 400)))
        setSeriesColor(&s1, FigureTheme.plain.seriesColors[0])
        f1.layers[0].series.append(s1)
        let fid1 = insertFigure(&state, f1)

        // 2. Parametric Lissajous
        var f2 = Figure(id: UUID(), name: "Parametric curve")
        f2.layers[0].title = "Lissajous (3:4)"
        f2.layers[0].bottom.title = "sin(3t)"
        f2.layers[0].left.title = "sin(4t)"
        var s2 = Series(
            id: UUID(), label: "Lissajous", kind: .line,
            source: .function(
                .parametric(x: "sin(3*t)", y: "sin(4*t)", from: 0, to: 2 * .pi, points: 400)))
        setSeriesColor(&s2, FigureTheme.plain.seriesColors[0])
        f2.layers[0].series.append(s2)
        _ = insertFigure(&state, f2)

        // 3. Polar rose r = cos(3t)
        var f3 = Figure(id: UUID(), name: "Polar rose")
        f3.layers[0].title = "r = cos(3t)"
        f3.layers[0].bottom.title = "x"
        f3.layers[0].left.title = "y"
        var s3 = Series(
            id: UUID(), label: "cos(3t)", kind: .line,
            source: .function(.polar(r: "cos(3*t)", theta: "t", from: 0, to: .pi, points: 400)))
        setSeriesColor(&s3, FigureTheme.plain.seriesColors[0])
        f3.layers[0].series.append(s3)
        _ = insertFigure(&state, f3)

        // 4. Table of 300 rows with formula columns x = (i-150)/7.5, y = sin(x)/x
        let tid = (try? state.addTable(name: "SincTable", rows: 300, columns: 2)) ?? UUID()
        state.tables[tid]?.columns[0].name = "x"
        state.tables[tid]?.columns[0].role = .x
        state.tables[tid]?.columns[1].name = "y"
        state.tables[tid]?.columns[1].role = .y
        if let tbl = state.tables[tid] {
            _ = try? state.addDerivation(
                name: "x formula",
                spec: .columnFormula(
                    ColumnFormulaSpec(table: tid, column: tbl.columns[0].id, expression: "(i-150)/7.5")))
            _ = try? state.addDerivation(
                name: "y formula",
                spec: .columnFormula(
                    ColumnFormulaSpec(table: tid, column: tbl.columns[1].id, expression: "sin(x)/x")))
        }

        let nid = addAboutNote(
            &state,
            text: """
                This sample shows Cartesian, parametric, and polar function figures alongside a 300-row table computed with column formulas.

                The figures were made with File ▸ New ▸ Function Plot, and SincTable uses formulas (i-150)/7.5 and sin(x)/x.

                Try editing the formula in SincTable or opening the Parametric curve and Polar rose figures from the sidebar.
                """)
        return (state, splitWorkspace(noteID: nid, figureID: fid1), 104)
    }
}

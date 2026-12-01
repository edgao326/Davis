import DavisNumerics
import Foundation

extension SampleBuilder {
    static func buildStatistics() -> (ProjectState, WorkspaceState, UInt64) {
        var rA = SplitMix64(seed: 31)
        var rB = SplitMix64(seed: 32)
        var rC = SplitMix64(seed: 33)
        let n = 60
        let a = (0..<n).map { _ in 10.0 + 2.0 * rA.normal() }
        let b = (0..<n).map { _ in 12.0 + 2.5 * rB.normal() }
        let c = (0..<n).map { _ in 9.0 + 1.5 * rC.normal() }

        var state = ProjectState()
        let tid = (try? state.addTable(name: "Groups", rows: n, columns: 3)) ?? UUID()
        state.tables[tid]?.columns[0].name = "A"
        state.tables[tid]?.columns[0].role = .y
        state.tables[tid]?.columns[0].values = .number(a)
        state.tables[tid]?.columns[1].name = "B"
        state.tables[tid]?.columns[1].role = .y
        state.tables[tid]?.columns[1].values = .number(b)
        state.tables[tid]?.columns[2].name = "C"
        state.tables[tid]?.columns[2].role = .y
        state.tables[tid]?.columns[2].values = .number(c)

        let tbl = state.tables[tid]!
        var boxFig = Figure(id: UUID(), name: "Box Plot")
        boxFig.layers[0].bottom.title = "Group (1: A, 2: B, 3: C)"
        boxFig.layers[0].left.title = "Value"
        boxFig.layers[0].legend.visible = false
        var boxSeries = Series(
            id: UUID(), label: "Groups", kind: .box,
            source: .columns(
                table: tid, x: nil, y: tbl.columns[0].id, xError: nil, yError: nil,
                extra: [tbl.columns[1].id, tbl.columns[2].id]))
        setSeriesColor(&boxSeries, FigureTheme.plain.seriesColors[0])
        boxFig.layers[0].series.append(boxSeries)
        let fid = insertFigure(&state, boxFig)

        var histFig = PlotFactory.figure(kind: .histogram, table: tbl, columns: [tbl.columns[0].id])
        histFig.name = "Histogram of A"
        histFig.layers[0].bottom.title = "A"
        histFig.layers[0].left.title = "Count"
        _ = insertFigure(&state, histFig)

        _ = try? state.addDerivation(
            name: "Column statistics",
            spec: .statistics(
                StatisticsSpec(
                    table: tid,
                    columns: [tbl.columns[0].id, tbl.columns[1].id, tbl.columns[2].id],
                    kind: .columns)))

        let nid = addAboutNote(
            &state,
            text: """
                This sample compares three groups of 60 observations with a box plot, a histogram of group A, and a live column-statistics table.

                It was made with Plot ▸ Statistical ▸ Box Plot, Plot ▸ Statistical ▸ Histogram, and Analysis ▸ Statistics on Columns.

                Try opening Histogram of A or the Column statistics table from the sidebar, or edit a value in Groups to see the summary update.
                """)
        return (state, splitWorkspace(noteID: nid, figureID: fid), 108)
    }

    static func buildMatrixContour() -> (ProjectState, WorkspaceState, UInt64) {
        var state = ProjectState()
        let mid = (try? state.addMatrix(name: "Surface", rows: 60, columns: 60)) ?? UUID()
        state.matrices[mid]?.xFrom = -3
        state.matrices[mid]?.xTo = 3
        state.matrices[mid]?.yFrom = -3
        state.matrices[mid]?.yTo = 3
        _ = try? state.addDerivation(
            name: "Surface formula",
            spec: .matrixFormula(
                MatrixFormulaSpec(
                    matrix: mid,
                    expression: "exp(-((x-1)^2+(y-1)^2)) + 0.6*exp(-((x+1)^2+(y+0.5)^2)/0.5)")))
        DerivationEngine.update(&state)

        var heatFig = Figure(id: UUID(), name: "Heatmap")
        heatFig.layers[0].bottom.title = "x"
        heatFig.layers[0].left.title = "y"
        heatFig.layers[0].legend.visible = false
        heatFig.layers[0].series.append(
            Series(id: UUID(), label: "Surface", kind: .heatmap, source: .matrix(mid)))
        let fid = insertFigure(&state, heatFig)

        var contFig = Figure(id: UUID(), name: "Contour")
        contFig.layers[0].bottom.title = "x"
        contFig.layers[0].left.title = "y"
        contFig.layers[0].legend.visible = false
        contFig.layers[0].series.append(
            Series(id: UUID(), label: "Surface", kind: .contourFilled, source: .matrix(mid)))
        _ = insertFigure(&state, contFig)

        let nid = addAboutNote(
            &state,
            text: """
                This sample evaluates a two-peak surface on a 60 × 60 matrix over −3…3 and displays it as a viridis heatmap and an eight-level contour plot.

                It was made with Matrix ▸ Edit Formula, Plot ▸ Matrix ▸ Heatmap, and Plot ▸ Matrix ▸ Contour.

                Try opening Surface and switching it from Data to Image in the editor header, or open Contour from the sidebar.
                """)
        return (state, splitWorkspace(noteID: nid, figureID: fid), 109)
    }

    static func buildTimeSeries() -> (ProjectState, WorkspaceState, UInt64) {
        var rng = SplitMix64(seed: 41)
        let n = 365
        let startEpoch = Date(timeIntervalSince1970: 1_735_689_600) // 2025-01-01T00:00:00Z
        var dates: [Double] = []
        var temps: [Double] = []
        dates.reserveCapacity(n)
        temps.reserveCapacity(n)
        for d in 0..<n {
            dates.append(startEpoch.timeIntervalSince1970 + Double(d) * 86_400)
            let seasonal = 10.0 + 8.0 * sin(2.0 * .pi * Double(d - 110) / 365.0)
            temps.append(seasonal + 2.0 * rng.normal())
        }

        var state = ProjectState()
        let tid = (try? state.addTable(name: "Weather2025", rows: n, columns: 2)) ?? UUID()
        state.tables[tid]?.columns[0].name = "date"
        state.tables[tid]?.columns[0].role = .x
        state.tables[tid]?.columns[0].values = .date(dates)
        state.tables[tid]?.columns[0].format = .date(pattern: "yyyy-MM-dd")
        state.tables[tid]?.columns[1].name = "temperature"
        state.tables[tid]?.columns[1].role = .y
        state.tables[tid]?.columns[1].values = .number(temps)

        let tbl = state.tables[tid]!
        var fig = PlotFactory.figure(kind: .line, table: tbl, columns: [tbl.columns[1].id])
        fig.name = "Time Series"
        fig.layers[0].bottom.title = "Date"
        fig.layers[0].bottom.labelFormat = .date("MMM yyyy")
        fig.layers[0].left.title = "Temperature (°C)"
        setSeriesColor(&fig.layers[0].series[0], RGBA(0.65, 0.65, 0.65, 1.0))
        fig.layers[0].series[0].style.line.width = 0.75

        let range = DataRange(table: tid, x: tbl.columns[0].id, y: tbl.columns[1].id)
        let smoothSpec = SmoothSpec(input: range, method: .movingAverage(points: 15))
        if let sid = try? state.addDerivation(name: "15-day moving average", spec: .smooth(smoothSpec)) {
            DerivationEngine.update(&state)
            if let deriv = state.derivations[sid], deriv.output.columns.count >= 2 {
                var s = Series(
                    id: UUID(), label: "15-day average", kind: .line,
                    source: .columns(
                        table: deriv.output.table, x: deriv.output.columns[0], y: deriv.output.columns[1],
                        xError: nil, yError: nil, extra: []))
                setSeriesColor(&s, FigureTheme.plain.seriesColors[0])
                s.style.line.width = 1.5
                fig.layers[0].series.append(s)
            }
        }
        let fid = insertFigure(&state, fig)

        let nid = addAboutNote(
            &state,
            text: """
                This sample plots 365 daily temperatures for 2025 on a calendar date axis with a 15-point moving average overlaid.

                It was made by plotting temperature against date with Plot ▸ Line and applying Analysis ▸ Smooth ▸ Moving Average with a window of 15.

                Try zooming into one month with the Zoom tool to see the date ticks adapt, or adjust the smoothing window in the Analysis tab.
                """)
        return (state, splitWorkspace(noteID: nid, figureID: fid), 110)
    }

    /// Generates the deterministic sample data files for `Resources/SampleData/`.
    public static func sampleDataFiles() -> [String: Data] {
        let decay = ReferenceData.D_exp()
        var decayCSV = "t,signal\n"
        var decayEuro = "t;signal\n"
        for (x, y) in zip(decay.x, decay.y) {
            decayCSV += String(format: "%.6g,%.6g\n", x, y)
            let sx = String(format: "%.6g", x).replacingOccurrences(of: ".", with: ",")
            let sy = String(format: "%.6g", y).replacingOccurrences(of: ".", with: ",")
            decayEuro += "\(sx);\(sy)\n"
        }

        let spec = ReferenceData.D_2peak()
        var specTSV = "x\tintensity\n"
        for (x, y) in zip(spec.x, spec.y) {
            specTSV += String(format: "%.6g\t%.6g\n", x, y)
        }

        var rA = SplitMix64(seed: 31)
        var rB = SplitMix64(seed: 32)
        var rC = SplitMix64(seed: 33)
        var groupsCSV = "A,B,C\n"
        for i in 0..<30 {
            let a = String(format: "%.4f", 10.0 + 2.0 * rA.normal())
            let b = (i == 5 || i == 18) ? "NA" : String(format: "%.4f", 12.0 + 2.5 * rB.normal())
            let c = (i == 12) ? "NA" : String(format: "%.4f", 9.0 + 1.5 * rC.normal())
            groupsCSV += "\(a),\(b),\(c)\n"
        }

        let files: [String: Data] = [
            "decay.csv": Data(decayCSV.utf8),
            "decay-european.csv": Data(decayEuro.utf8),
            "spectrum.tsv": Data(specTSV.utf8),
            "groups.csv": Data(groupsCSV.utf8),
        ]
        return files.merging(labSampleDataFiles()) { first, _ in first }
    }
}

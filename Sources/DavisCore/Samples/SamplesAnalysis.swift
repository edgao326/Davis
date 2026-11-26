import DavisNumerics
import Foundation

extension SampleBuilder {
    static func buildExponentialDecay() -> (ProjectState, WorkspaceState, UInt64) {
        let d = ReferenceData.D_exp()
        var state = ProjectState()
        let tid = (try? state.addTable(name: "Decay", rows: d.x.count, columns: 2)) ?? UUID()
        state.tables[tid]?.columns[0].name = "t"
        state.tables[tid]?.columns[0].role = .x
        state.tables[tid]?.columns[0].values = .number(d.x)
        state.tables[tid]?.columns[1].name = "signal"
        state.tables[tid]?.columns[1].role = .y
        state.tables[tid]?.columns[1].values = .number(d.y)

        let tbl = state.tables[tid]!
        var fig = PlotFactory.figure(kind: .scatter, table: tbl, columns: [tbl.columns[1].id])
        fig.name = "Exponential Decay"
        fig.layers[0].bottom.title = "t"
        fig.layers[0].left.title = "signal"

        let range = DataRange(table: tid, x: tbl.columns[0].id, y: tbl.columns[1].id)
        var fitSpec = FitSpec(input: range, model: .expDecay(order: 1))
        fitSpec.tolerance = 1e-12
        fitSpec.maxIterations = 10_000
        fitSpec.errorScaling = .scaled
        if let did = try? state.addDerivation(name: "Exponential decay fit", spec: .fit(fitSpec)) {
            DerivationEngine.update(&state)
            if let deriv = state.derivations[did], deriv.output.columns.count >= 2 {
                var fitSeries = Series(
                    id: UUID(), label: "Exp decay fit", kind: .line,
                    source: .columns(
                        table: deriv.output.table, x: deriv.output.columns[0], y: deriv.output.columns[1],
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
                This sample fits a first-order exponential decay to noisy time-series data and records the parameters in the Results panel.

                It was made by plotting signal against t with Plot ▸ Scatter and running Analysis ▸ Quick Fit ▸ Exponential Decay.

                Try toggling Residuals column in the Analysis tab, or restrict the fit range with the Range tool.
                """)
        return (state, splitWorkspace(noteID: nid, figureID: fid), 105)
    }

    static func buildMultiPeak() -> (ProjectState, WorkspaceState, UInt64) {
        let d = ReferenceData.D_2peak()
        var state = ProjectState()
        let tid = (try? state.addTable(name: "Spectrum", rows: d.x.count, columns: 2)) ?? UUID()
        state.tables[tid]?.columns[0].name = "x"
        state.tables[tid]?.columns[0].role = .x
        state.tables[tid]?.columns[0].values = .number(d.x)
        state.tables[tid]?.columns[1].name = "intensity"
        state.tables[tid]?.columns[1].role = .y
        state.tables[tid]?.columns[1].values = .number(d.y)

        let tbl = state.tables[tid]!
        var fig = PlotFactory.figure(kind: .line, table: tbl, columns: [tbl.columns[1].id])
        fig.name = "Multi-Peak Spectrum"
        fig.layers[0].bottom.title = "x"
        fig.layers[0].left.title = "intensity"

        let range = DataRange(table: tid, x: tbl.columns[0].id, y: tbl.columns[1].id)
        var fitSpec = FitSpec(input: range, model: .multiGauss(peaks: 2), centres: [2.8, 6.8])
        fitSpec.tolerance = 1e-12
        fitSpec.maxIterations = 10_000
        fitSpec.errorScaling = .scaled
        if let did = try? state.addDerivation(name: "Two-peak Gaussian fit", spec: .fit(fitSpec)) {
            DerivationEngine.update(&state)
            if let deriv = state.derivations[did], deriv.output.columns.count >= 2 {
                var fitSeries = Series(
                    id: UUID(), label: "2-peak fit", kind: .line,
                    source: .columns(
                        table: deriv.output.table, x: deriv.output.columns[0], y: deriv.output.columns[1],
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
                This sample resolves two overlapping Gaussian peaks from a noisy spectrum using a live two-peak fit.

                It was made by plotting intensity against x with Plot ▸ Line and choosing Analysis ▸ Fit Multi-Peak ▸ Gaussian with two peaks.

                Try switching the profile to Lorentzian in the Analysis tab, or use Pick Centres to place starting positions by clicking on the plot.
                """)
        return (state, splitWorkspace(noteID: nid, figureID: fid), 106)
    }

    static func buildSignalProcessing(tableOnly: Bool) -> (ProjectState, WorkspaceState, UInt64) {
        let d = ReferenceData.D_signal()
        var state = ProjectState()
        let tid = (try? state.addTable(name: "Signal", rows: d.x.count, columns: 2)) ?? UUID()
        state.tables[tid]?.columns[0].name = "t"
        state.tables[tid]?.columns[0].role = .x
        state.tables[tid]?.columns[0].values = .number(d.x)
        state.tables[tid]?.columns[1].name = "v"
        state.tables[tid]?.columns[1].role = .y
        state.tables[tid]?.columns[1].values = .number(d.y)

        if tableOnly {
            return (state, singleTableWorkspace(tableID: tid), 1107)
        }

        let tbl = state.tables[tid]!
        var fig = PlotFactory.figure(kind: .line, table: tbl, columns: [tbl.columns[1].id])
        fig.name = "Signal Processing"
        fig.layers[0].bottom.title = "t (s)"
        fig.layers[0].left.title = "v"
        setSeriesColor(&fig.layers[0].series[0], RGBA(0.65, 0.65, 0.65, 1.0))
        fig.layers[0].series[0].style.line.width = 0.75

        let range = DataRange(table: tid, x: tbl.columns[0].id, y: tbl.columns[1].id)
        let lpSpec = FFTFilterSpec(input: range, kind: .low, f1: 10, keepDC: true)
        if let lpID = try? state.addDerivation(name: "Low-pass 10 Hz", spec: .fftFilter(lpSpec)) {
            DerivationEngine.update(&state)
            if let deriv = state.derivations[lpID], deriv.output.columns.count >= 2 {
                var s = Series(
                    id: UUID(), label: "Low-pass 10 Hz", kind: .line,
                    source: .columns(
                        table: deriv.output.table, x: deriv.output.columns[0], y: deriv.output.columns[1],
                        xError: nil, yError: nil, extra: []))
                setSeriesColor(&s, FigureTheme.plain.seriesColors[0])
                s.style.line.width = 1.25
                fig.layers[0].series.append(s)
            }
        }

        let sgSpec = SmoothSpec(input: range, method: .savitzkyGolay(left: 5, right: 5, order: 3))
        if let sgID = try? state.addDerivation(name: "Savitzky-Golay", spec: .smooth(sgSpec)) {
            DerivationEngine.update(&state)
            if let deriv = state.derivations[sgID], deriv.output.columns.count >= 2 {
                var s = Series(
                    id: UUID(), label: "Savitzky-Golay", kind: .line,
                    source: .columns(
                        table: deriv.output.table, x: deriv.output.columns[0], y: deriv.output.columns[1],
                        xError: nil, yError: nil, extra: []))
                setSeriesColor(&s, FigureTheme.plain.seriesColors[1])
                s.style.line.width = 1.25
                fig.layers[0].series.append(s)
            }
        }
        let fid = insertFigure(&state, fig)

        let dt = d.x.count > 1 ? (d.x[1] - d.x[0]) : 1.0
        let fftSpec = FFTSpec(table: tid, real: tbl.columns[1].id, x: tbl.columns[0].id, interval: dt)
        if let fftID = try? state.addDerivation(name: "FFT", spec: .fft(fftSpec)) {
            DerivationEngine.update(&state)
            if let deriv = state.derivations[fftID], deriv.output.columns.count >= 4 {
                var specFig = Figure(id: UUID(), name: "Amplitude Spectrum")
                specFig.layers[0].bottom.title = "Frequency (Hz)"
                specFig.layers[0].left.title = "Amplitude"
                var s = Series(
                    id: UUID(), label: "Amplitude", kind: .line,
                    source: .columns(
                        table: deriv.output.table, x: deriv.output.columns[0], y: deriv.output.columns[3],
                        xError: nil, yError: nil, extra: []))
                setSeriesColor(&s, FigureTheme.plain.seriesColors[0])
                specFig.layers[0].series.append(s)
                _ = insertFigure(&state, specFig)
            }
        }

        let nid = addAboutNote(
            &state,
            text: """
                This sample compares a noisy signal with a 10 Hz low-pass FFT filter and a Savitzky-Golay smooth, and includes the FFT amplitude spectrum.

                It was made using Analysis ▸ FFT Filter ▸ Low Pass, Analysis ▸ Smooth ▸ Savitzky-Golay, and Analysis ▸ FFT.

                Try opening Amplitude Spectrum from the sidebar to see the 5 Hz and 40 Hz peaks, or change the filter cutoff in the Analysis tab.
                """)
        return (state, splitWorkspace(noteID: nid, figureID: fid), 107)
    }
}

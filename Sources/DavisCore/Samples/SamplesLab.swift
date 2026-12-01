import DavisNumerics
import Foundation

/// The Davis 2.0 measurement-to-report lab and its unseen pilot datasets.
extension SampleBuilder {
    public static let labDataFiles = [
        "cooling-lab.csv", "cup-trials.csv", "pilot-spring.csv", "pilot-reaction.csv",
    ]

    /// Water cooling in a beaker: 21 readings every 30 s, one missed reading at 330 s.
    static func coolingCurve() -> (time: [Double], temperature: [Double], error: [Double]) {
        var rng = SplitMix64(seed: 121)
        let time = (0...20).map { Double($0) * 30 }
        let temperature = time.map { t -> Double in
            let value = 22 + 58 * exp(-t / 400) + 0.4 * rng.normal()
            return t == 330 ? .nan : (value * 10).rounded() / 10
        }
        return (time, temperature, Array(repeating: 0.5, count: time.count))
    }

    /// Temperature drop after 10 minutes in two kinds of cup, eight trials each; trial 6 of
    /// the plain cup was not recorded.
    static func cupTrials() -> (cup: [String], drop: [Double]) {
        var insulated = SplitMix64(seed: 122)
        var plain = SplitMix64(seed: 123)
        var cup: [String] = []
        var drop: [Double] = []
        for i in 0..<8 {
            cup.append("Insulated")
            drop.append(((18 + 1.5 * insulated.normal()) * 10).rounded() / 10)
            let value = ((27 + 2 * plain.normal()) * 10).rounded() / 10
            cup.append("Plain")
            drop.append(i == 5 ? .nan : value)
        }
        return (cup, drop)
    }

    static func buildCoolingLab() -> (ProjectState, WorkspaceState, UInt64) {
        let curve = coolingCurve()
        var state = ProjectState()
        let tid = (try? state.addTable(name: "Cooling curve", rows: curve.time.count, columns: 3)) ?? UUID()
        state.tables[tid]?.columns[0].name = "Time (s)"
        state.tables[tid]?.columns[0].role = .x
        state.tables[tid]?.columns[0].values = .number(curve.time)
        state.tables[tid]?.columns[1].name = "Temperature (°C)"
        state.tables[tid]?.columns[1].role = .y
        state.tables[tid]?.columns[1].values = .number(curve.temperature)
        state.tables[tid]?.columns[2].name = "dT (°C)"
        state.tables[tid]?.columns[2].role = .yError
        state.tables[tid]?.columns[2].values = .number(curve.error)

        let trials = cupTrials()
        let cid = (try? state.addTable(name: "Cup trials", rows: trials.cup.count, columns: 2)) ?? UUID()
        state.tables[cid]?.columns[0].name = "Cup"
        state.tables[cid]?.columns[0].role = .label
        state.tables[cid]?.columns[0].values = .text(trials.cup)
        state.tables[cid]?.columns[1].name = "Drop after 10 min (°C)"
        state.tables[cid]?.columns[1].role = .y
        state.tables[cid]?.columns[1].values = .number(trials.drop)

        guard let tbl = state.tables[tid] else { return (state, WorkspaceState(), 111) }
        var fig = PlotFactory.figure(kind: .scatter, table: tbl, columns: [tbl.columns[1].id])
        fig.name = "Temperature vs time"
                fig.layers[0].bottom.title = "Time (s)"
        fig.layers[0].left.title = "Temperature (°C)"

        let range = DataRange(
            table: tid, x: tbl.columns[0].id, y: tbl.columns[1].id, yError: tbl.columns[2].id)
        var fitSpec = FitSpec(input: range, model: .expDecay(order: 1))
        fitSpec.weighting = .yError
        fitSpec.residuals = true
        if let did = try? state.addDerivation(name: "Cooling fit", spec: .fit(fitSpec)) {
            DerivationEngine.update(&state)
            if let d = state.derivations[did], d.output.columns.count >= 2 {
                var fitSeries = Series(
                    id: UUID(), label: "Exponential decay fit", kind: .line,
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
                This lab follows one experiment from measurements to a report: a beaker of hot water cooling for ten minutes, and the temperature drop in two kinds of cup over eight trials each. Each table states its units, keeps the thermometer uncertainty (±0.5 °C) as a Y error column, and leaves the two missed readings empty so they are counted as excluded rather than guessed.

                The figure was made with Plot ▸ Create Graph ▸ Scatter, and the curve with Analyze ▸ Fit a Relationship using the exponential decay model, weighted by dT. Its result lists each parameter with its standard error and the residuals of every reading.

                Try the tutorial From Measurements to a Report, or open Cup trials and compare the two cups. To practise on data you have not seen, import pilot-spring.csv or pilot-reaction.csv from the sample data.
                """)
        return (state, splitWorkspace(noteID: nid, figureID: fid), 111)
    }

    static func labSampleDataFiles() -> [String: Data] {
        func cell(_ value: Double, _ format: String = "%.1f") -> String {
            value.isFinite ? String(format: format, value) : ""
        }
        let curve = coolingCurve()
        var cooling = "Time (s),Temperature (°C),dT (°C)\n"
        for i in curve.time.indices {
            cooling += "\(cell(curve.time[i], "%.0f")),\(cell(curve.temperature[i])),\(cell(curve.error[i]))\n"
        }
        let trials = cupTrials()
        var cups = "Cup,Drop after 10 min (°C)\n"
        for (cup, drop) in zip(trials.cup, trials.drop) { cups += "\(cup),\(cell(drop))\n" }

        var springRNG = SplitMix64(seed: 124)
        var spring = "Mass (kg),Extension (cm),dExtension (cm)\n"
        for i in 1...10 {
            let mass = Double(i) * 0.05
            let ext = 32.7 * mass + 0.3 * springRNG.normal()
            spring += "\(cell(mass, "%.2f")),\(cell(ext, "%.2f")),0.10\n"
        }

        var dominant = SplitMix64(seed: 125)
        var other = SplitMix64(seed: 126)
        var reaction = "Hand,Reaction time (ms)\n"
        for i in 0..<10 {
            reaction += "Dominant,\(cell(245 + 20 * dominant.normal(), "%.0f"))\n"
            let value = 262 + 22 * other.normal()
            reaction += "Other,\(i == 7 ? "NA" : cell(value, "%.0f"))\n"
        }
        return [
            "cooling-lab.csv": Data(cooling.utf8),
            "cup-trials.csv": Data(cups.utf8),
            "pilot-spring.csv": Data(spring.utf8),
            "pilot-reaction.csv": Data(reaction.utf8),
        ]
    }
}

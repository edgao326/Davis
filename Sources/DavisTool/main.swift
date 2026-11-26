import DavisCore
import DavisIO
import DavisNumerics
import DavisPlot
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func six(_ x: Double) -> String {
    String(format: "%.6g", x)
}

func demo() {
    let s = ReferenceData.S03()
    let p = Fitting.polynomial(x: s.x, y: s.y, sigma: nil, order: 2, errorScaling: .scaled)
    print("Polynomial fit (order 2) of S03")
    for pair in zip(["a0", "a1", "a2"], zip(p.parameters, p.errors)) {
        print("  \(pair.0) = \(six(pair.1.0)) ± \(six(pair.1.1))")
    }
    print("  chi2/dof = \(six(p.chi2 / Double(p.dof)))   R2 = \(six(p.r2))")
    let d = ReferenceData.D_exp()
    let model = BuiltinModel.expDecay1.model()
    let initial = InitialGuess.guess(for: .expDecay1, x: d.x, y: d.y)
    let f = Fitting.fit(
        FitProblem(x: d.x, y: d.y, model: model, initial: initial),
        FitOptions(
            tolerance: 1e-12, maxIterations: 10000,
            errorScaling: .scaled))
    print("Exponential decay fit of D_exp")
    for pair in zip(model.parameterNames, zip(f.parameters, f.errors)) {
        print("  \(pair.0) = \(six(pair.1.0)) ± \(six(pair.1.1))")
    }
    print("  chi2/dof = \(six(f.chi2 / Double(f.dof)))   R2 = \(six(f.r2))")
}

func importCommand(_ args: [String]) {
    guard args.count >= 3,
        let outIndex = args.firstIndex(of: "--out"), outIndex + 1 < args.count
    else {
        fail("usage: DavisTool import <file> --out <project.davis>")
    }
    let input = URL(fileURLWithPath: args[2])
    guard let data = try? Data(contentsOf: input) else { fail("cannot read input") }
    let options = TextImporter.detect(data)
    let imported: ImportedTable
    do {
        imported = try TextImporter.read(data, options: options)
    } catch {
        fail("cannot import input")
    }
    var state = ProjectState()
    let name = input.deletingPathExtension().lastPathComponent
    do {
        let id = try state.addTable(name: name, rows: imported.rowCount, columns: 0)
        state.tables[id]?.columns = imported.columns.map { $0.column }
    } catch {
        fail("cannot create table")
    }
    let out = URL(fileURLWithPath: args[outIndex + 1])
    do {
        try ProjectCodec.write(state, workspace: WorkspaceState(), to: out)
    } catch {
        fail("cannot write project")
    }
    print("Imported \(imported.rowCount) rows, \(imported.columns.count) columns -> \(out.path)")
}

func info(_ args: [String]) {
    guard args.count >= 3 else { fail("usage: DavisTool info <project.davis>") }
    let loaded: (state: ProjectState, workspace: WorkspaceState, warnings: [String])
    do {
        loaded = try ProjectCodec.read(from: URL(fileURLWithPath: args[2]))
    } catch {
        fail("cannot read project")
    }
    let state = loaded.state
    print(
        "items: \(state.tables.count) tables, \(state.matrices.count) matrices, "
            + "\(state.figures.count) figures, \(state.notes.count) notes")
    for table in state.tables.values.sorted(by: { $0.name < $1.name }) {
        print("  table \(table.name): \(table.rowCount) rows x \(table.columns.count) columns")
        for column in table.columns {
            let kind: String
            switch column.values {
            case .number: kind = "number"
            case .date: kind = "date"
            case .text: kind = "text"
            }
            print("    \(column.name) (\(column.role.rawValue), \(kind))")
        }
    }
    for d in state.derivations.values.sorted(by: { $0.name < $1.name }) {
        let status: String
        switch d.status {
        case .ok: status = "ok"
        case .failed(let message): status = "failed: \(message)"
        }
        print("  analysis \(d.name): \(status)")
    }
    for warning in loaded.warnings {
        print("warning: \(warning)")
    }
}

func bench() {
    let clock = ContinuousClock()
    func timed(_ body: () -> Void) -> Double {
        let start = clock.now
        body()
        let d = clock.now - start
        return Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18
    }
    var rows: [(name: String, budget: Double, measured: Double)] = []

    // Formula recompute over 1,000,000 rows.
    var state = ProjectState()
    let tableID = (try? state.addTable(name: "B", rows: 1_000_000, columns: 2)) ?? UUID()
    if let t = state.tables[tableID] {
        state.tables[tableID]?.columns[0].values = .number((0..<1_000_000).map(Double.init))
        _ = try? state.addDerivation(
            name: "f",
            spec: .columnFormula(
                .init(table: tableID, column: t.columns[1].id, expression: "col(\"1\")*2")))
    }
    DerivationEngine.update(&state)
    state.tables[tableID]?.columns[0].revision += 1
    let formulaTime = timed { DerivationEngine.update(&state) }
    rows.append(("Formula recompute, 1,000,000 rows", 0.5, formulaTime))

    // Nonlinear fit: 100,000 points, 4 parameters.
    let n = 100_000
    let fx = (0..<n).map { Double($0) * 0.0001 - 5 }
    let fy = fx.map { 1 + 10 * sqrt(2 / .pi) / 1.5 * exp(-2 * pow(($0 - 0.5) / 1.5, 2)) }
    var fitState = ProjectState()
    let fitTable = (try? fitState.addTable(name: "F", rows: n, columns: 2)) ?? UUID()
    if let t = fitState.tables[fitTable] {
        fitState.tables[fitTable]?.columns[0].values = .number(fx)
        fitState.tables[fitTable]?.columns[1].values = .number(fy)
        let spec = FitSpec(
            input: .init(
                table: fitTable, x: t.columns[0].id,
                y: t.columns[1].id),
            model: .gauss)
        _ = try? fitState.addDerivation(name: "fit", spec: .fit(spec))
    }
    let fitTime = timed { DerivationEngine.update(&fitState) }
    rows.append(("Nonlinear fit, 100,000 points, 4 parameters", 0.5, fitTime))

    // FFT of 1,048,576 points.
    let fftN = 1_048_576
    let signal = (0..<fftN).map { sin(Double($0) * 0.01) + sin(Double($0) * 0.05) }
    let fftTime = timed {
        _ = FFT.transform(re: signal, im: [Double](repeating: 0, count: fftN), inverse: false)
    }
    rows.append(("FFT, 1,048,576 points", 0.2, fftTime))

    // Paste 100,000 x 10 cells.
    var pasteState = ProjectState()
    let pasteTable = (try? pasteState.addTable(name: "P", rows: 1, columns: 1)) ?? UUID()
    let block = [[String]](repeating: [String](repeating: "1.5", count: 10), count: 100_000)
    let pasteTime = timed {
        try? pasteState.paste(table: pasteTable, at: (row: 0, column: 0), rows: block)
    }
    rows.append(("Paste 100,000 x 10 cells", 1.0, pasteTime))

    // Encode + decode a project of 50 tables x 10,000 rows.
    var big = ProjectState()
    for i in 0..<50 {
        if let id = try? big.addTable(name: "T\(i)", rows: 10_000, columns: 2) {
            big.tables[id]?.columns[0].values = .number([Double](repeating: 1.5, count: 10_000))
            big.tables[id]?.columns[1].values = .number([Double](repeating: 2.5, count: 10_000))
        }
    }
    let codecTime = timed {
        if let files = try? ProjectCodec.encode(big, workspace: WorkspaceState()) {
            _ = try? ProjectCodec.decode(files)
        }
    }
    rows.append(("Encode+decode, 50 tables x 10,000 rows", 1.0, codecTime))

    // Scene build + draw: 5 series x 10,000 points.
    var plotState = ProjectState()
    let plotTID = (try? plotState.addTable(name: "P5", rows: 10_000, columns: 6)) ?? UUID()
    let xs10k = (0..<10_000).map { Double($0) * 0.001 }
    plotState.tables[plotTID]?.columns[0].values = .number(xs10k)
    plotState.tables[plotTID]?.columns[0].role = .x
    for c in 1...5 {
        let ys = xs10k.map { sin($0 * Double(c)) + Double(c) * 0.2 }
        plotState.tables[plotTID]?.columns[c].values = .number(ys)
        plotState.tables[plotTID]?.columns[c].role = .y
    }
    var plotFig = Figure(id: UUID(), name: "Bench5x10k")
    if let tbl = plotState.tables[plotTID] {
        for c in 1...5 {
            let s = Series(
                id: UUID(), label: "y\(c)", kind: .line,
                source: .columns(
                    table: plotTID, x: tbl.columns[0].id, y: tbl.columns[c].id,
                    xError: nil, yError: nil, extra: []))
            plotFig.layers[0].series.append(s)
        }
    }
    let scene5x10kTime = timed {
        let sc = SceneBuilder.build(plotFig, data: plotState)
        _ = FigureExport.png(sc, dpi: 72)
    }
    rows.append(("Scene build+draw, 5 series x 10,000 pts", 0.05, scene5x10kTime))

    // Heatmap 500 x 500 scene build + draw.
    var matState = ProjectState()
    let matID = (try? matState.addMatrix(name: "H500", rows: 500, columns: 500)) ?? UUID()
    var matVals = [Double](repeating: 0, count: 250_000)
    for r in 0..<500 {
        let y = Double(r) / 500.0
        for c in 0..<500 {
            let x = Double(c) / 500.0
            matVals[r * 500 + c] = sin(x * 6.28) * cos(y * 6.28)
        }
    }
    matState.matrices[matID]?.values = matVals
    var matFig = Figure(id: UUID(), name: "BenchH500")
    matFig.layers[0].series.append(
        Series(id: UUID(), label: "H500", kind: .heatmap, source: .matrix(matID)))
    let heatmapTime = timed {
        let sc = SceneBuilder.build(matFig, data: matState)
        _ = FigureExport.png(sc, dpi: 72)
    }
    rows.append(("Heatmap 500 x 500 build+draw", 0.10, heatmapTime))

    print("operation                                        budget   measured   status")
    for row in rows {
        let status = row.measured <= row.budget ? "ok" : "MISS"
        print(
            row.name.padding(toLength: 48, withPad: " ", startingAt: 0)
                + String(format: "%6.2f", row.budget) + "s   "
                + String(format: "%7.3f", row.measured) + "s   " + status)
    }
}

func buildS03Figure() -> (state: ProjectState, figure: Figure) {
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

    let table = state.tables[tid]
    let xID = table?.columns[0].id
    let yID = table?.columns[1].id ?? UUID()
    let dxID = table?.columns[2].id
    let dyID = table?.columns[3].id

    let fit = Fitting.polynomial(x: s.x, y: s.y, sigma: nil, order: 2, errorScaling: .scaled)
    let expr = "\(fit.parameters[0]) + (\(fit.parameters[1]))*x + (\(fit.parameters[2]))*x^2"

    let theme = FigureTheme.plain
    var fig = Figure(id: UUID(), name: "S03")
    fig.layers[0].bottom.title = "x (mm)"
    fig.layers[0].left.title = "Signal (a.u.)"

    var scatter = Series(
        id: UUID(), label: "y", kind: .scatter,
        source: .columns(table: tid, x: xID, y: yID, xError: dxID, yError: dyID, extra: []))
    scatter.style.symbol.visible = true
    scatter.style.symbol.shape = .circle
    scatter.style.symbol.size = theme.symbolSize
    scatter.style.symbol.fill = theme.seriesColors[0]
    scatter.style.errorBars.color = theme.seriesColors[0]
    scatter.style.errorBars.width = theme.errorBarWidth
    scatter.style.errorBars.cap = theme.errorBarCap

    var curve = Series(
        id: UUID(), label: "Quadratic fit", kind: .line,
        source: .function(.cartesian(expression: expr, from: s.x.min() ?? 1, to: s.x.max() ?? 11, points: 200)))
    curve.style.line.color = theme.ink
    curve.style.line.width = theme.lineWidth

    fig.layers[0].series = [scatter, curve]
    return (state, fig)
}

func renderCommand(_ args: [String]) {
    guard args.count >= 3,
        let outIndex = args.firstIndex(of: "--out"), outIndex + 1 < args.count
    else {
        fail("usage: DavisTool render <project.davis> --figure <name> --out <file.pdf|png|svg> [--dpi 300]")
    }
    let projectPath = args[2]
    let figureName: String? = args.firstIndex(of: "--figure").flatMap {
        $0 + 1 < args.count ? args[$0 + 1] : nil
    }
    let dpi: Double = args.firstIndex(of: "--dpi").flatMap {
        $0 + 1 < args.count ? Double(args[$0 + 1]) : nil
    } ?? 300
    let outURL = URL(fileURLWithPath: args[outIndex + 1])

    let state: ProjectState
    let figure: Figure
    if projectPath == "--empty" {
        var s = ProjectState()
        let fid = (try? s.addFigure(name: figureName ?? "Figure1")) ?? UUID()
        state = s
        figure = s.figures[fid] ?? Figure(id: fid, name: "Figure1")
    } else if projectPath == "--s03" {
        let built = buildS03Figure()
        state = built.state
        figure = built.figure
    } else if projectPath == "--matrix-heatmap" || projectPath == "--matrix-contour" {
        let built = buildSample9Figure(contour: projectPath == "--matrix-contour")
        state = built.state
        figure = built.figure
    } else {
        guard let loaded = try? ProjectCodec.read(from: URL(fileURLWithPath: projectPath)) else {
            fail("cannot read project")
        }
        state = loaded.state
        if let name = figureName {
            guard let found = state.figures.values.first(where: { $0.name == name }) else {
                fail("figure not found: \(name)")
            }
            figure = found
        } else if let first = state.figures.values.sorted(by: { $0.name < $1.name }).first {
            figure = first
        } else {
            fail("project has no figures")
        }
    }

    let scene = SceneBuilder.build(figure, data: state)
    let ext = outURL.pathExtension.lowercased()
    do {
        switch ext {
        case "pdf":
            try FigureExport.pdf(scene).write(to: outURL)
        case "png":
            try FigureExport.png(scene, dpi: dpi, transparent: false).write(to: outURL)
        case "svg":
            try Data(FigureExport.svg(scene).utf8).write(to: outURL)
        default:
            fail("unsupported format: \(ext) (use .pdf, .png, or .svg)")
        }
    } catch {
        fail("cannot write output: \(error)")
    }
    print("Rendered \(figure.name) -> \(outURL.path)")
}

let args = CommandLine.arguments
if args.count < 2 { fail("usage: DavisTool <demo|import|info|bench|render|gallery|make-samples|docs|make-icon>") }
switch args[1] {
case "demo": demo()
case "bench": bench()
case "import": importCommand(args)
case "info": info(args)
case "render": renderCommand(args)
case "gallery": galleryCommand(args)
case "make-samples": makeSamplesCommand(args)
case "docs": docsCommand(args)
case "make-icon": IconCommand.run(args)
default: fail("unknown subcommand")
}

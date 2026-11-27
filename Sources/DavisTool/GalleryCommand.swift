import DavisCore
import DavisNumerics
import DavisPlot
import Foundation

func buildSample9Figure(contour: Bool) -> (state: ProjectState, figure: Figure) {
    var state = ProjectState()
    let n = 60
    let mid = (try? state.addMatrix(name: "Surface", rows: n, columns: n)) ?? UUID()
    state.matrices[mid]?.xFrom = -3
    state.matrices[mid]?.xTo = 3
    state.matrices[mid]?.yFrom = -3
    state.matrices[mid]?.yTo = 3
    var vals = [Double](repeating: 0, count: n * n)
    for r in 0..<n {
        let y = -3.0 + 6.0 * Double(r) / Double(n - 1)
        for c in 0..<n {
            let x = -3.0 + 6.0 * Double(c) / Double(n - 1)
            vals[r * n + c] =
                exp(-((x - 1) * (x - 1) + (y - 1) * (y - 1)))
                + 0.6 * exp(-((x + 1) * (x + 1) + (y + 0.5) * (y + 0.5)) / 0.5)
        }
    }
    state.matrices[mid]?.values = vals

    var fig = Figure(id: UUID(), name: contour ? "Sample9Contour" : "Sample9Heatmap")
    fig.layers[0].title = contour ? "Sample 9 — Contour (8 levels)" : "Sample 9 — Heatmap (viridis)"
    fig.layers[0].bottom.title = "x"
    fig.layers[0].left.title = "y"
    fig.layers[0].legend.visible = false
    var s = Series(
        id: UUID(), label: "Surface", kind: contour ? .contourFilled : .heatmap,
        source: .matrix(mid))
    s.style.colorMap.name = "viridis"
    s.style.contour.levels = 8
    fig.layers[0].series = [s]
    return (state, fig)
}

/// `DavisTool gallery --out build/gallery.png`: renders one page with one small layer
/// per SeriesKind (part-3 M3).
func galleryCommand(_ args: [String]) {
    guard let outIndex = args.firstIndex(of: "--out"), outIndex + 1 < args.count else {
        fail("usage: DavisTool gallery --out <file.png|pdf|svg>")
    }
    let outURL = URL(fileURLWithPath: args[outIndex + 1])

    var state = ProjectState()
    let s03 = ReferenceData.S03()

    // Table 1: S03 data
    let tS03 = (try? state.addTable(name: "S03", rows: s03.x.count, columns: 4)) ?? UUID()
    state.tables[tS03]?.columns[0].values = .number(s03.x)
    state.tables[tS03]?.columns[1].values = .number(s03.y)
    state.tables[tS03]?.columns[2].values = .number(s03.xError ?? [])
    state.tables[tS03]?.columns[3].values = .number(s03.yError ?? [])
    let s03X = state.tables[tS03]?.columns[0].id
    let s03Y = state.tables[tS03]?.columns[1].id ?? UUID()
    let s03DX = state.tables[tS03]?.columns[2].id
    let s03DY = state.tables[tS03]?.columns[3].id

    // Table 2: Grouped bars & pie
    let tCat = (try? state.addTable(name: "Cat", rows: 4, columns: 4)) ?? UUID()
    state.tables[tCat]?.columns[0].values = .number([1, 2, 3, 4])
    state.tables[tCat]?.columns[1].values = .number([4.2, 7.1, 5.5, 8.4])
    state.tables[tCat]?.columns[2].values = .number([3.1, 5.8, 6.4, 4.9])
    state.tables[tCat]?.columns[3].values = .text(["A", "B", "C", "D"])
    let catX = state.tables[tCat]?.columns[0].id
    let catY1 = state.tables[tCat]?.columns[1].id ?? UUID()
    let catY2 = state.tables[tCat]?.columns[2].id ?? UUID()
    let catLbl = state.tables[tCat]?.columns[3].id

    // Table 3: Box plot (3 groups)
    let tBox = (try? state.addTable(name: "Box", rows: 10, columns: 3)) ?? UUID()
    state.tables[tBox]?.columns[0].values = .number(s03.y)
    state.tables[tBox]?.columns[1].values = .number(s03.y.map { $0 * 0.8 + 1.5 })
    state.tables[tBox]?.columns[2].values = .number(s03.y.map { $0 * 1.1 - 0.5 })
    let box1 = state.tables[tBox]?.columns[0].id ?? UUID()
    let box2 = state.tables[tBox]?.columns[1].id ?? UUID()
    let box3 = state.tables[tBox]?.columns[2].id ?? UUID()

    // Table 4: Vectors (XYXY and XYAM)
    let tVec = (try? state.addTable(name: "Vec", rows: 5, columns: 6)) ?? UUID()
    state.tables[tVec]?.columns[0].values = .number([1, 2, 3, 4, 5])
    state.tables[tVec]?.columns[1].values = .number([1, 2, 1.5, 3, 2])
    state.tables[tVec]?.columns[2].values = .number([1.8, 2.7, 3.6, 4.8, 5.5])
    state.tables[tVec]?.columns[3].values = .number([1.9, 2.5, 2.6, 3.8, 2.9])
    state.tables[tVec]?.columns[4].values = .number([0.3, 0.8, 1.2, 0.5, -0.4])
    state.tables[tVec]?.columns[5].values = .number([0.9, 1.0, 0.8, 1.1, 0.9])
    let vx = state.tables[tVec]?.columns[0].id
    let vy = state.tables[tVec]?.columns[1].id ?? UUID()
    let vx2 = state.tables[tVec]?.columns[2].id ?? UUID()
    let vy2 = state.tables[tVec]?.columns[3].id ?? UUID()
    let vang = state.tables[tVec]?.columns[4].id ?? UUID()
    let vmag = state.tables[tVec]?.columns[5].id ?? UUID()

    let theme = FigureTheme.modern
    let entries: [(String, [Series])] = [
        ("Line", [makeSeries("y", .line, .columns(table: tS03, x: s03X, y: s03Y, xError: nil, yError: nil, extra: []), theme, 0)]),
        ("Scatter", [makeSeries("y", .scatter, .columns(table: tS03, x: s03X, y: s03Y, xError: s03DX, yError: s03DY, extra: []), theme, 0)]),
        ("Line + Symbol", [makeSeries("y", .lineSymbol, .columns(table: tS03, x: s03X, y: s03Y, xError: nil, yError: nil, extra: []), theme, 1)]),
        ("Spline", [makeSeries("y", .spline, .columns(table: tS03, x: s03X, y: s03Y, xError: nil, yError: nil, extra: []), theme, 2)]),
        ("Steps (V)", [makeSeries("y", .stepsVertical, .columns(table: tS03, x: s03X, y: s03Y, xError: nil, yError: nil, extra: []), theme, 3)]),
        ("Steps (H)", [makeSeries("y", .stepsHorizontal, .columns(table: tS03, x: s03X, y: s03Y, xError: nil, yError: nil, extra: []), theme, 4)]),
        ("Drop Lines", [makeSeries("y", .dropLines, .columns(table: tS03, x: s03X, y: s03Y, xError: nil, yError: nil, extra: []), theme, 5)]),
        ("Area", [makeSeries("y", .area, .columns(table: tS03, x: s03X, y: s03Y, xError: nil, yError: nil, extra: []), theme, 0)]),
        ("Columns", [
            makeSeries("A", .columns, .columns(table: tCat, x: catX, y: catY1, xError: nil, yError: nil, extra: []), theme, 0),
            makeSeries("B", .columns, .columns(table: tCat, x: catX, y: catY2, xError: nil, yError: nil, extra: []), theme, 1),
        ]),
        ("Bars", [
            makeSeries("A", .bars, .columns(table: tCat, x: catX, y: catY1, xError: nil, yError: nil, extra: []), theme, 0),
            makeSeries("B", .bars, .columns(table: tCat, x: catX, y: catY2, xError: nil, yError: nil, extra: []), theme, 1),
        ]),
        ("Histogram", [makeSeries("S03", .histogram, .columns(table: tS03, x: nil, y: s03Y, xError: nil, yError: nil, extra: []), theme, 2)]),
        ("Box", [makeSeries("Groups", .box, .columns(table: tBox, x: nil, y: box1, xError: nil, yError: nil, extra: [box2, box3]), theme, 0)]),
        ("Pie", [makeSeries("Shares", .pie, .columns(table: tCat, x: catLbl, y: catY1, xError: nil, yError: nil, extra: []), theme, 0)]),
        ("Vectors XYXY", [makeSeries("v", .vectorsXYXY, .columns(table: tVec, x: vx, y: vy, xError: nil, yError: nil, extra: [vx2, vy2]), theme, 0)]),
        ("Vectors XYAM", [makeSeries("v", .vectorsXYAM, .columns(table: tVec, x: vx, y: vy, xError: nil, yError: nil, extra: [vang, vmag]), theme, 1)]),
        ("Function", [makeSeries("sin(x)", .line, .function(.cartesian(expression: "sin(x)", from: 0, to: 6.283, points: 100)), theme, 2)]),
    ]

    let cols = 4
    let rows = 4
    var fig = Figure(id: UUID(), name: "Gallery", theme: theme)
    fig.width = 960
    fig.height = 760
    fig.baseFontSize = 8
    fig.layers = []

    let pad = 0.02
    let cellW = (1.0 - pad * Double(cols + 1)) / Double(cols)
    let cellH = (1.0 - pad * Double(rows + 1)) / Double(rows)

    for (idx, entry) in entries.enumerated() {
        let r = idx / cols
        let c = idx % cols
        var layer = Layer(id: UUID(), theme: theme)
        layer.title = entry.0
        layer.legend.visible = entry.0 == "Pie" || entry.1.count > 1
        if entry.1.first?.kind == .bars {
            layer.bottom.majorGrid = layer.left.majorGrid
            layer.left.majorGrid = nil
            layer.legend.position = .bottomRight
        } else if entry.1.first?.kind == .columns {
            layer.legend.position = .topLeft
        }
        let x = pad + Double(c) * (cellW + pad)
        let y = 1.0 - pad - Double(r + 1) * cellH - Double(r) * pad
        layer.frame = UnitRect(x: x, y: y, width: cellW, height: cellH)
        layer.series = entry.1
        fig.layers.append(layer)
    }

    let scene = SceneBuilder.build(fig, data: state, theme: theme)
    let ext = outURL.pathExtension.lowercased()
    do {
        if ext == "pdf" {
            try FigureExport.pdf(scene).write(to: outURL)
        } else if ext == "svg" {
            try Data(FigureExport.svg(scene).utf8).write(to: outURL)
        } else {
            try FigureExport.png(scene, dpi: 144).write(to: outURL)
        }
        print("Rendered gallery -> \(outURL.path)")
    } catch {
        fail("cannot write \(outURL.path): \(error)")
    }
}

private func makeSeries(
    _ label: String, _ kind: SeriesKind, _ source: SeriesSource,
    _ theme: FigureTheme, _ colorIdx: Int
) -> Series {
    let color = theme.seriesColors[colorIdx % theme.seriesColors.count]
    var s = Series(id: UUID(), label: label, kind: kind, source: source)
    s.style.line.visible = kind != .histogram
    s.style.line.color = color
    s.style.line.width = kind == .lineSymbol ? theme.lineSymbolLineWidth : theme.lineWidth
    s.style.symbol.visible = (kind == .scatter || kind == .lineSymbol)
    s.style.symbol.shape = .circle
    s.style.symbol.size = kind == .lineSymbol ? theme.lineSymbolSize : theme.symbolSize
    s.style.symbol.fill = color
    s.style.symbol.edge = theme.page
    s.style.symbol.edgeWidth = kind == .lineSymbol ? theme.axisLineWidth : 0
    s.style.fill.visible = true
    s.style.fill.color = color
    s.style.fill.opacity = (kind == .area || kind == .box) ? theme.areaOpacity : 1
    s.style.errorBars.color = color
    s.style.bars.gapPercent = theme.barGapPercent
    return s
}

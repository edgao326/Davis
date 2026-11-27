import Foundation
import Testing

@testable import DavisCore

@Test func columnEntriesDistinguishBlankAndPopulatedValues() {
    #expect(!ColumnValues.number([.nan, .nan]).hasEntries())
    #expect(!ColumnValues.text(["", ""]).hasEntries())
    #expect(ColumnValues.number([0, .nan]).hasEntries())
    #expect(ColumnValues.date([0, .nan]).hasEntries())
    #expect(ColumnValues.text(["", "abc"]).hasEntries(from: 1))
    #expect(!ColumnValues.date([0, .nan]).hasEntries(from: 1))
}
@Test func projectJSONRoundTripsEveryModelType() throws {
    var p = ProjectState()
    let folder = try p.addFolder(name: "Data")
    let table = try p.addTable(name: "T", rows: 2, columns: 2, in: folder)
    let matrix = try p.addMatrix(name: "M", rows: 2, columns: 2)
    _ = try p.addFigure(name: "F")
    _ = try p.addNote(name: "N", kind: .python)
    try p.setCell(table: table, column: 0, row: 0, text: "1")
    try p.setCell(table: table, column: 1, row: 0, text: "2")
    try p.setMatrixCell(matrix: matrix, row: 0, column: 0, value: 2)
    guard let y = p.tables[table]?.columns[1].id else {
        Issue.record()
        return
    }
    let spec = IntegrateSpec(input: DataRange(table: table, x: nil, y: y))
    _ = try p.addDerivation(name: "int", spec: .integrate(spec))
    p.results = [
        ResultCard(
            title: "r",
            result: AnalysisResult(
                title: "r", parameters: [.init(name: "a", value: 1, error: 0.1)],
                statistics: ["chi2": 1]))
    ]
    p.themes = FigureTheme.builtins
    let data = try JSONEncoder().encode(p)
    let decoded = try JSONDecoder().decode(ProjectState.self, from: data)
    #expect(decoded == p)
}

@Test func rgbaHexCodec() throws {
    let color = try #require(RGBA(hex: "#0072B2"))
    #expect(color.hex == "#0072B2FF")
    #expect(RGBA(hex: "80FF0000")?.hex == "#80FF0000")
    #expect(RGBA(hex: "bad") == nil)
    #expect(RGBA(hex: "#XYZXYZ") == nil)
    let data = try JSONEncoder().encode(color)
    #expect(String(decoding: data, as: UTF8.self) == "\"#0072B2FF\"")
    #expect(try JSONDecoder().decode(RGBA.self, from: data) == color)
    #expect(try JSONDecoder().decode(RGBA.self, from: Data("\"#0072B2\"".utf8)) == color)
}

@Test func figureThemeMatchesUISpec() {
    #expect(FigureTheme.builtins.map { $0.name } == ["Plain", "Boxed", "Grid", "Presentation"])
    let plain = FigureTheme.plain
    #expect(plain.page.hex == "#FFFFFFFF")
    #expect(plain.ink.hex == "#1A1A1AFF")
    #expect(plain.fontFamily == "Helvetica Neue")
    #expect(plain.baseFontSize == 10)
    #expect(plain.axisLineWidth == 0.75)
    #expect(plain.majorTickLength == 4 && plain.minorTickLength == 2)
    #expect(plain.tickDirection == .out && plain.frameStyle == .open)
    #expect(plain.majorGrid == nil)
    #expect(
        plain.seriesColors.map { $0.hex } == [
            "#0072B2FF", "#D55E00FF", "#009E73FF", "#CC79A7FF",
            "#E69F00FF", "#56B4E9FF", "#666666FF",
        ])
    #expect(plain.lineWidth == 1.25 && plain.symbolSize == 5)
    #expect(
        plain.symbolCycle == [
            .circle, .square, .triangleUp, .diamond,
            .triangleDown, .plus, .cross,
        ])
    #expect(plain.lineSymbolLineWidth == 1.0 && plain.lineSymbolSize == 4.5)
    #expect(plain.barGapPercent == 20 && plain.areaOpacity == 0.25)
    #expect(plain.errorBarWidth == 0.75 && plain.errorBarCap == 3)
    #expect(plain.curveDashes == [.solid, .dashed, .dotted])
    #expect(plain.legendInset == 8 && plain.legendSample == 20 && plain.legendRowGap == 3)
    #expect(plain.colorMap == "viridis")
    #expect(FigureTheme.boxed.frameStyle == .boxed)
    #expect(FigureTheme.boxed.tickDirection == .in)
    #expect(FigureTheme.grid.majorGrid?.width == 0.5)
    #expect(FigureTheme.grid.majorGrid?.color.hex == "#DDDDDDFF")
    #expect(FigureTheme.presentation.baseFontSize == 14)
    #expect(FigureTheme.presentation.lineWidth == 2.0)
    #expect(FigureTheme.presentation.symbolSize == 8)
}

@Test func sizePresetsMatchUISpec() {
    let presets = FigureSizePreset.builtins
    #expect(
        presets.map { $0.name } == [
            "Default", "Single column", "1.5 column",
            "Double column", "Square", "Slide 16:9",
        ])
    #expect(presets[0].width == 432 && presets[0].height == 324 && presets[0].baseFontSize == 10)
    let mm = 72.0 / 25.4
    #expect(abs(presets[1].width - 89 * mm) < 0.01 && presets[1].baseFontSize == 7)
    #expect(abs(presets[2].width - 120 * mm) < 0.01 && presets[2].baseFontSize == 8)
    #expect(abs(presets[3].width - 183 * mm) < 0.01 && presets[3].baseFontSize == 8)
    #expect(abs(presets[4].height - 89 * mm) < 0.01)
    #expect(abs(presets[5].width - 254 * mm) < 0.01 && presets[5].baseFontSize == 14)
}

@Test func newFigureDefaultsAndThemeEdits() throws {
    var p = ProjectState()
    let f = try p.addFigure(name: "F")
    let figure = try #require(p.figures[f])
    #expect(figure.width == 432 && figure.height == 324 && figure.baseFontSize == 10)
    #expect(figure.layers.count == 1)
    #expect(figure.layers[0].frameStyle == .open)
    #expect(figure.layers[0].bottom.visible && figure.layers[0].left.visible)
    #expect(!figure.layers[0].top.visible && !figure.layers[0].right.visible)
    #expect(figure.themeName == FigureTheme.modern.name)
    #expect(figure.layers[0].bottom.color == FigureTheme.modern.ink)
    #expect(figure.fontFamily == FigureTheme.modern.fontFamily)
    #expect(figure.layers[0].bottom.majorGrid == nil)
    #expect(figure.layers[0].left.majorGrid == FigureTheme.modern.majorGrid)

    try p.applyTheme(figure: f, theme: .boxed)
    let boxed = try #require(p.figures[f])
    #expect(boxed.themeName == FigureTheme.boxed.name)
    #expect(boxed.layers[0].top.visible && boxed.layers[0].right.visible)
    #expect(!boxed.layers[0].top.labelsVisible)
    #expect(boxed.layers[0].bottom.color == FigureTheme.boxed.ink)
    #expect(boxed.layers[0].bottom.tickDirection == .in)

    try p.applyTheme(figure: f, theme: .grid)
    #expect(p.figures[f]?.layers[0].bottom.majorGrid != nil)

    try p.setFigureSize(figure: f, preset: .square)
    let sized = try #require(p.figures[f])
    #expect(abs(sized.width - sized.height) < 0.01 && sized.baseFontSize == 7)
    try p.setFigureSize(figure: f, presetNamed: "Slide 16:9")
    #expect(p.figures[f]?.baseFontSize == 14)
    #expect(throws: EditError.self) {
        try p.setFigureSize(figure: f, presetNamed: "nonsense")
    }
}

@Test func treeEditsHappyAndFailure() throws {
    var p = ProjectState()
    let f = try p.addFolder(name: "F")
    let t = try p.addTable(name: "T", in: f)
    #expect(p.parent(of: .table(t)) == f)
    try p.rename(.table(t), to: " Data ")
    #expect(p.tables[t]?.name == "Data")
    let other = try p.addFolder(name: "Other")
    try p.move(.table(t), to: other, at: 0)
    #expect(p.parent(of: .table(t)) == other)
    let copy = try p.duplicate(.table(t))
    #expect(copy != .table(t))
    #expect(throws: EditError.self) { try p.move(.folder(p.rootFolder), to: other) }
    #expect(throws: EditError.self) { try p.delete(.folder(p.rootFolder)) }
    #expect(throws: EditError.self) { try p.rename(.table(UUID()), to: "x") }
    try p.delete(.table(t))
    #expect(p.tables[t] == nil)
}

@Test func newColumnsUseUniqueSpreadsheetNames() throws {
    var project = ProjectState()
    let id = try project.addTable(name: "Data", rows: 1, columns: 27)
    #expect(project.tables[id]?.columns.prefix(3).map(\.name) == ["A", "B", "C"])
    #expect(project.tables[id]?.columns.suffix(3).map(\.name) == ["Y", "Z", "AA"])
    try project.setColumnName(table: id, column: 0, name: "AB")
    #expect(throws: EditError.self) {
        try project.setColumnName(table: id, column: 1, name: " AB ")
    }
    #expect(project.tables[id]?.columns[1].name == "B")
    try project.addColumn(table: id)
    try project.insertColumn(table: id, at: 0)
    #expect(project.tables[id]?.columns.last?.name == "AC")
    #expect(project.tables[id]?.columns.first?.name == "AD")
}

@Test func tableCellRowsAndColumnsEdits() throws {
    var p = ProjectState()
    let t = try p.addTable(name: "T", rows: 3, columns: 2)
    try p.setCell(table: t, column: 1, row: 0, text: "2.5")
    guard case .number(let values) = p.tables[t]?.columns[1].values else {
        Issue.record()
        return
    }
    #expect(values[0] == 2.5)
    #expect(throws: EditError.self) { try p.setCell(table: t, column: 1, row: 1, text: "bad") }
    #expect(throws: EditError.self) { try p.setCell(table: t, column: 5, row: 0, text: "1") }
    #expect(throws: EditError.self) { try p.setCell(table: t, column: 0, row: 9, text: "1") }
    try p.setValues(table: t, column: 1, values: [1, 2, 3])
    #expect(throws: EditError.self) { try p.setValues(table: t, column: 1, values: [1]) }
    try p.paste(table: t, at: (row: 2, column: 2), rows: [["4", "5"]])
    #expect(p.tables[t]?.columns.count == 4)
    #expect(p.tables[t]?.rowCount == 3)
    try p.clear(table: t, rows: 0..<1, columns: [1])
    try p.insertRows(table: t, at: 1, count: 2)
    #expect(p.tables[t]?.rowCount == 5)
    try p.removeRows(table: t, rows: 1..<2)
    #expect(p.tables[t]?.rowCount == 4)
    try p.setRowCount(table: t, rows: 2)
    #expect(p.tables[t]?.rowCount == 2)
    #expect(throws: EditError.self) { try p.insertRows(table: t, at: 9, count: 1) }
    #expect(throws: EditError.self) { try p.removeRows(table: t, rows: 0..<9) }
    #expect(throws: EditError.self) { try p.setRowCount(table: t, rows: -1) }
}

@Test func columnPropertyMaskAndToolEdits() throws {
    var p = ProjectState()
    let t = try p.addTable(name: "T", rows: 4, columns: 1)
    _ = try p.addColumn(table: t, name: "y")
    #expect(p.tables[t]?.columns.count == 2)
    let inserted = try p.insertColumn(table: t, at: 0, name: "first")
    #expect(p.tables[t]?.columns.first?.id == inserted)
    try p.moveColumn(table: t, from: 0, to: 2)
    #expect(p.tables[t]?.columns[2].id == inserted)
    try p.setColumnName(table: t, column: 2, name: " x ")
    #expect(p.tables[t]?.columns[2].name == "x")
    try p.setColumnComment(table: t, column: 2, comment: "c")
    try p.setColumnRole(table: t, column: 2, role: .x)
    try p.setColumnFormat(table: t, column: 2, format: .decimal(places: 2))
    try p.setColumnWidth(table: t, column: 2, width: 120)
    try p.setColumnType(table: t, column: 2, type: "text")
    try p.setColumnType(table: t, column: 2, type: "number")
    #expect(throws: EditError.self) { try p.setColumnType(table: t, column: 2, type: "bogus") }
    try p.mask(table: t, column: 2, rows: 0..<2)
    #expect(p.tables[t]?.columns[2].masked.contains(0) == true)
    try p.unmask(table: t, column: 2, rows: 0..<1)
    #expect(p.tables[t]?.columns[2].masked.contains(0) == false)
    try p.clearMasks(table: t, column: 2)
    #expect(p.tables[t]?.columns[2].masked.ranges.isEmpty == true)
    try p.fill(table: t, columns: [0], with: .rowNumbers)
    try p.fill(table: t, columns: [1], with: .random(seed: 42))
    try p.normalize(table: t, columns: [0])
    try p.sort(table: t, columns: [0, 1], by: 0, ascending: false, together: true)
    try p.removeColumns(table: t, columns: [1])
    #expect(p.tables[t]?.columns.count == 2)
    #expect(throws: EditError.self) { try p.removeColumns(table: t, columns: [9]) }
}

@Test func matrixEditsHappyAndFailure() throws {
    var p = ProjectState()
    let m = try p.addMatrix(name: "M", rows: 2, columns: 2)
    try p.setMatrixCell(matrix: m, row: 0, column: 0, value: 2)
    try p.setMatrixCell(matrix: m, row: 1, column: 1, value: 2)
    try p.setMatrixCell(matrix: m, row: 0, column: 1, value: 0)
    try p.setMatrixCell(matrix: m, row: 1, column: 0, value: 0)
    #expect(try p.determinant(matrix: m) == 4)
    try p.invert(matrix: m)
    #expect(p.matrices[m]?.values[0] == 0.5)
    try p.transpose(matrix: m)
    try p.mirrorHorizontally(matrix: m)
    try p.mirrorVertically(matrix: m)
    try p.setMatrixSize(matrix: m, rows: 3, columns: 3)
    #expect(p.matrices[m]?.values.count == 9)
    try p.setMatrixCoordinates(matrix: m, xFrom: 0, xTo: 2, yFrom: 0, yTo: 2)
    #expect(throws: EditError.self) { try p.setMatrixCell(matrix: m, row: 9, column: 0, value: 1) }
    #expect(throws: EditError.self) { try p.setMatrixSize(matrix: m, rows: 0, columns: 1) }
    #expect(throws: EditError.self) {
        try p.setMatrixCoordinates(matrix: m, xFrom: 2, xTo: 1, yFrom: 0, yTo: 1)
    }
    let table = try p.matrixToTable(matrix: m)
    #expect(p.tables[table]?.columns.count == 3)
    let back = try p.tableToMatrix(table: table)
    #expect(p.matrices[back]?.rows == 3)
}

@Test func figureEditsPlotFactoryAndDependents() throws {
    var p = ProjectState()
    let t = try p.addTable(name: "T", rows: 2, columns: 2)
    guard let table = p.tables[t] else {
        Issue.record()
        return
    }
    let series = PlotFactory.series(
        kind: .line, table: table,
        columns: [table.columns[1].id])
    #expect(series[0].label == table.columns[1].name)
    #expect(PlotFactory.xColumn(for: 1, in: table)?.id == table.columns[0].id)
    let f = try p.addFigure(name: "F")
    let layer = try p.addLayer(figure: f)
    try p.arrangeLayers(figure: f, rows: 1, columns: 2)
    let sid = try p.addSeries(figure: f, layer: layer, series: series[0])
    try p.updateSeries(figure: f, series: sid) { $0.label = "new" }
    try p.updateAxis(figure: f, layer: layer, position: .bottom) { $0.title = "x" }
    try p.updateAxis(figure: f, layer: layer, position: .left) { $0.scale = .log10 }
    let aid = try p.addAnnotation(figure: f, layer: layer, annotation: .text(.init(text: "a")))
    #expect(p.dependents(of: .table(t)) == [.figure(f)])
    try p.removeAnnotation(figure: f, annotation: aid)
    try p.removeSeries(figure: f, series: sid)
    #expect(throws: EditError.self) { try p.removeSeries(figure: f, series: sid) }
    #expect(throws: EditError.self) { try p.removeAnnotation(figure: f, annotation: aid) }
    try p.removeLayer(figure: f, layer: layer)
    let lastLayer = try #require(p.figures[f]?.layers[0].id)
    #expect(throws: EditError.self) { try p.removeLayer(figure: f, layer: lastLayer) }
}

@Test func tableDisplayLabelBecomesPlotTitle() throws {
    var project = ProjectState()
    let id = try project.addTable(name: "Decay", rows: 2, columns: 2)
    var table = try #require(project.tables[id])
    table.label = "First-order decay"
    let figure = PlotFactory.figure(kind: .scatter, table: table, columns: [table.columns[1].id])
    #expect(figure.layers.first?.title == "First-order decay")
    #expect(figure.layers.first?.series.first?.label == "B")
}

@Test func plotAxesUseColumnMetadata() throws {
    var project = ProjectState()
    let id = try project.addTable(name: "Decay", rows: 2, columns: 2)
    var table = try #require(project.tables[id])
    table.columns[0].longName = "Time"
    table.columns[0].unit = "s"
    table.columns[1].unit = "V"
    let figure = PlotFactory.figure(kind: .scatter, table: table, columns: [table.columns[1].id])
    #expect(figure.layers.first?.bottom.title == "Time (s)")
    #expect(figure.layers.first?.left.title == "B (V)")
}

/// The role rules on a table `x, y, dx(xErr), dy(yErr), x2(X), y2`.
private func roleTable(_ p: inout ProjectState) throws -> (UUID, [UUID]) {
    let t = try p.addTable(name: "Roles", rows: 3, columns: 6)
    let roles: [(String, ColumnRole)] = [
        ("x", .x), ("y", .y), ("dx", .xError),
        ("dy", .yError), ("x2", .x), ("y2", .y),
    ]
    for (index, spec) in roles.enumerated() {
        p.tables[t]?.columns[index].name = spec.0
        p.tables[t]?.columns[index].role = spec.1
    }
    return (t, p.tables[t]?.columns.map { $0.id } ?? [])
}

@Test func plotFactoryRoleRulesAndMapping() throws {
    var p = ProjectState()
    let (t, c) = try roleTable(&p)
    guard let table = p.tables[t] else {
        Issue.record()
        return
    }
    let series = PlotFactory.series(kind: .scatter, table: table, columns: [c[1], c[5]])
    #expect(series.count == 2)
    guard case .columns(let table1, let x1, let y1, let xe1, let ye1, _) = series[0].source,
        case .columns(_, let x2, let y2, let xe2, let ye2, _) = series[1].source
    else {
        Issue.record()
        return
    }
    #expect(table1 == t && y1 == c[1] && y2 == c[5])
    #expect(x1 == c[0] && x2 == c[4])
    #expect(xe1 == c[2] && ye1 == c[3])
    #expect(xe2 == nil && ye2 == nil)
    #expect(series[0].style.line.visible == false)
    #expect(series[0].style.symbol.visible == true)
    #expect(series[0].style.errorBars.plus && series[0].style.errorBars.minus)
    #expect(!series[1].style.errorBars.plus)
    #expect(series[0].style.symbol.fill == ColumnRolePalette.plotColor(for: .y))
    #expect(series[1].style.symbol.fill == ColumnRolePalette.plotColor(for: .y))
    #expect(series[0].style.errorBars.color == ColumnRolePalette.plotColor(for: .yError))
    #expect(series[0].style.symbol.shape == .circle)
    #expect(series[1].style.symbol.shape == .square)
    // Mapping sentence.
    #expect(
        PlotFactory.mappingDescription(table: table, columns: [c[1], c[5]])
            == "Y: y, y2 · X: x, x2")
    // No X column at all → row number.
    var p2 = ProjectState()
    let t2 = try p2.addTable(name: "Nox", rows: 2, columns: 1)
    try p2.setColumnRole(table: t2, column: 0, role: .y)
    guard let nox = p2.tables[t2] else {
        Issue.record()
        return
    }
    #expect(
        PlotFactory.mappingDescription(table: nox, columns: [nox.columns[0].id])
            == "Y: A · X: row number")
}

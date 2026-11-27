import DavisCore
import DavisIO
import Foundation
import Testing

@Suite("SciprjImportTests")
struct SciprjImportTests {
    private func fixtureURL(_ name: String) -> URL {
        let testFile = URL(fileURLWithPath: #filePath)
        return testFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Support/legacy/\(name)")
    }

    @Test func surfacePlotRecordsImportAll3DSources() throws {
        let (state, report) = try SciprjReader.read(url: fixtureURL("3d-plots.sciprj"))
        #expect(report.figuresImported == 5)
        #expect(report.notImported.isEmpty)
        let figures = Dictionary(uniqueKeysWithValues: state.figures.values.map { ($0.name, $0) })
        let function = try #require(figures["Surface"]?.plot3D)
        #expect(function.source == .function(.init(
            expression: "sin(x)*cos(y)", xFrom: -3, xTo: 3, yFrom: -2, yTo: 2)))
        #expect(function.zTitle == "Height")
        #expect(function.camera.zoom == 1.2)
        #expect(figures["Surface"]?.layers.first?.title == "**Wave**")
        let matrix = try #require(state.matrices.values.first)
        #expect(figures["MatrixGraph"]?.plot3D?.source == .matrix(matrix.id))
        let table = try #require(state.tables.values.first)
        let ids = table.columns.map(\.id)
        for (name, style) in [("PointGraph", XYZPlotStyle.scatter), ("LineGraph", .line), ("BarGraph", .bars)] {
            #expect(figures[name]?.plot3D?.source == .columns(
                table: table.id, x: ids[0], y: ids[1], z: ids[2], style: style))
        }
        #expect(figures["LineGraph"]?.plot3D?.showsColorLegend == false)
        #expect(figures["BarGraph"]?.plot3D?.showsAxes == false)
        #expect(state.folders[state.rootFolder]?.children.first == figures["Surface"].map { .figure($0.id) })
    }

    @Test func simple2DPlotMatchesSpec() throws {
        let (state, report) = try SciprjReader.read(url: fixtureURL("simple-2dplot.sciprj"))
        #expect(report.scidavisVersion == "0.2.0")
        #expect(report.tablesImported == 1)
        #expect(report.figuresImported == 1)

        let table = try #require(state.tables.values.first)
        #expect(table.rowCount == 7)
        #expect(table.columns.count == 2)
        #expect(table.columns[0].role == .x)
        #expect(table.columns[1].role == .y)
        if case .number(let xs) = table.columns[0].values {
            #expect(abs(xs[0] - 1.0) < 1e-12)
            #expect(abs(xs[6] - 8.2) < 1e-12)
        } else {
            Issue.record("Expected numeric X column")
        }

        let figure = try #require(state.figures.values.first)
        let layer = try #require(figure.layers.first)
        #expect(layer.title == "Simple 2D plot *(from (x,y) values)*")
        #expect(layer.bottom.title == "X values")
        #expect(layer.left.title == "Y values")
        #expect(layer.left.min == -4.0)
        #expect(layer.left.max == 6.0)
        #expect(layer.bottom.min == 0.0)
        #expect(layer.bottom.max == 10.0)
        #expect(layer.series.count == 1)
        #expect(layer.series[0].kind == .scatter)
        if case .columns(let tid, let xid, let yid, _, _, _) = layer.series[0].source {
            #expect(tid == table.id)
            #expect(xid == table.columns[0].id)
            #expect(yid == table.columns[1].id)
        } else {
            Issue.record("Expected columns series")
        }
        #expect(!report.notImported.isEmpty)
        #expect(report.notImported.contains("legend shadow"))
        #expect(!report.notImported.contains("legend position"))
        #expect(!report.notImported.contains("custom fonts"))
        #expect(!report.notImported.contains("curve colours"))
        try expectSimplePlotStyle(layer)
    }

    @Test func twoAxes2DPlotImportsFourColumnsTwoSeriesAndMatrix() throws {
        let (state, report) = try SciprjReader.read(url: fixtureURL("2axes-2dplot.sciprj"))
        #expect(report.tablesImported == 1)
        #expect(report.figuresImported == 1)
        #expect(report.matricesImported == 1)

        let table = try #require(state.tables.values.first)
        #expect(table.columns.count == 4)
        #expect(table.columns.map(\.role) == [.x, .y, .x, .y])

        let figure = try #require(state.figures.values.first)
        let layer = try #require(figure.layers.first)
        #expect(layer.series.count == 2)
        #expect(layer.title == "**Plot with 4 axes**")
        #expect(layer.series[0].style.symbol.shape == .circle)
        #expect(layer.series[1].style.symbol.shape == .square)
        #expect(layer.series[1].style.symbol.fill == RGBA(1, 0, 0))
        #expect(layer.series[1].xAxis == .top)
        #expect(layer.series[1].yAxis == .right)

        let matrix = try #require(state.matrices.values.first)
        #expect(matrix.rows == 32)
        #expect(matrix.columns == 32)
    }

    @Test func exempleSessionImportsFormulaColumn() throws {
        let (state, report) = try SciprjReader.read(url: fixtureURL("exemple-session.sciprj"))
        #expect(report.tablesImported == 1)
        let table = try #require(state.tables.values.first)
        #expect(table.rowCount == 30)
        let hasFormula = state.derivations.values.contains {
            if case .columnFormula = $0.spec { return true }
            return false
        }
        #expect(hasFormula)
    }

    @Test func testProjectImportsVersionTableAndLineSeries() throws {
        let (state, report) = try SciprjReader.read(url: fixtureURL("testProject.sciprj"))
        #expect(report.scidavisVersion == "1.0.4")
        let table = try #require(state.tables.values.first)
        #expect(table.rowCount == 30)
        #expect(table.columns.count == 2)
        let figure = try #require(state.figures.values.first)
        let layer = try #require(figure.layers.first)
        #expect(layer.series.count == 1)
        #expect(layer.series[0].kind == .line)
    }

    @Test func gzippedAndTruncatedFilesHandledCleanly() throws {
        // Test .sciprj.gz via /usr/bin/gzip
        let src = fixtureURL("simple-2dplot.sciprj")
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("davis-legacy-\(UUID().uuidString).sciprj.gz")
        defer { try? FileManager.default.removeItem(at: tmp) }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/gzip")
        proc.arguments = ["-c", src.path]
        let pipe = Pipe()
        proc.standardOutput = pipe
        try proc.run()
        let gzData = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        try gzData.write(to: tmp)

        let (gzState, gzReport) = try SciprjReader.read(url: tmp)
        #expect(gzReport.tablesImported == 1)
        #expect(gzReport.figuresImported == 1)
        try expectSimplePlotStyle(try #require(gzState.figures.values.first?.layers.first))

        // Truncated file returns a readable SciprjError instead of crashing
        let raw = try String(contentsOf: src, encoding: .utf8)
        let truncated = String(raw.prefix(raw.count / 3))
        #expect(throws: SciprjError.self) {
            _ = try SciprjReader.read(text: truncated)
        }
    }

    @Test func customCurveStyleSurvivesProjectRoundTrip() throws {
        let raw = try String(contentsOf: fixtureURL("simple-2dplot.sciprj"), encoding: .utf8)
        let styled = raw.split(separator: "\n", omittingEmptySubsequences: false).map { line in
            line.hasPrefix("curve\t")
                ? "curve\tTable1_1\tTable1_2\t2\t0\t#80332211\t1\t3\t11\t14\t#123456\t-1\t0\t0\t0\t2\t2\t0\t0\t6\t1"
                : String(line)
        }.joined(separator: "\n")
        let (state, _) = try SciprjReader.read(text: styled)
        let figure = try #require(state.figures.values.first)
        let curve = try #require(figure.layers.first?.series.first)
        #expect(curve.kind == .lineSymbol)
        #expect(curve.style.line.color.hex == "#33221180")
        #expect(curve.style.line.dash == .dashed)
        #expect(curve.style.line.width == 3)
        #expect(curve.style.symbol.shape == .star)
        #expect(curve.style.symbol.edge.hex == "#123456FF")
        #expect(curve.style.symbol.edgeWidth == 2)
        #expect(curve.style.symbol.fill.alpha == 0)
        let decoded = try JSONDecoder().decode(Figure.self, from: JSONEncoder().encode(figure))
        #expect(decoded == figure)
    }

    private func expectSimplePlotStyle(_ layer: Layer) throws {
        let curve = try #require(layer.series.first)
        #expect(curve.style.symbol.shape == .diamond)
        #expect(curve.style.symbol.size == 15)
        #expect(curve.style.symbol.fill == RGBA(0, 1, 0))
        #expect(curve.style.symbol.edge == .black)
        #expect(curve.style.symbol.edgeWidth == 1)
        #expect(layer.titleFont == FigureFont(family: "Times New Roman", size: 16, bold: true))
        #expect(layer.bottom.titleFont == FigureFont(family: "Times New Roman", size: 12, bold: true))
        #expect(layer.bottom.tickFont == FigureFont(family: "Times New Roman", size: 12))
        #expect(layer.legend.font == FigureFont(family: "Times New Roman", size: 12, bold: true))
        #expect(layer.legend.labels?[curve.id] == "Table1_2")
        #expect(layer.legend.framed)
        guard case .custom(let x, let y) = layer.legend.position else {
            Issue.record("Expected a custom legend position")
            return
        }
        #expect(abs(x - 0.663551401869159) < 1e-12)
        #expect(abs(y - 0.884057971014493) < 1e-12)
    }
}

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

        let (_, gzReport) = try SciprjReader.read(url: tmp)
        #expect(gzReport.tablesImported == 1)
        #expect(gzReport.figuresImported == 1)

        // Truncated file returns a readable SciprjError instead of crashing
        let raw = try String(contentsOf: src, encoding: .utf8)
        let truncated = String(raw.prefix(raw.count / 3))
        #expect(throws: SciprjError.self) {
            _ = try SciprjReader.read(text: truncated)
        }
    }
}

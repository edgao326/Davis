import CoreGraphics
import DavisCore
import DavisNumerics
import DavisPlot
import Foundation
import ImageIO
import PDFKit
import Testing

@Suite("ExportAndPrintTests")
struct ExportAndPrintTests {
    @Test func extremeRasterDimensionsAndColorsDoNotTrap() {
        #expect(FigureExport.png(Scene(size: CGSize(width: CGFloat.infinity, height: 100))).isEmpty)
        #expect(FigureExport.png(Scene(size: CGSize(width: 100, height: 100)), dpi: .infinity).isEmpty)
        #expect(FigureExport.png(Scene(size: CGSize(width: 100_000, height: 100_000))).isEmpty)
        #expect(RGBA(.nan, -.infinity, 1e30, 1).hex == "#0000FFFF")
    }
    @Test func s03PdfContainsAxisTitlesAndTickLabels() throws {
        let s = ReferenceData.S03()
        var state = ProjectState()
        let tid = try state.addTable(name: "S03", rows: s.x.count, columns: 2)
        state.tables[tid]?.columns[0].name = "x"
        state.tables[tid]?.columns[0].role = .x
        state.tables[tid]?.columns[0].values = .number(s.x)
        state.tables[tid]?.columns[1].name = "y"
        state.tables[tid]?.columns[1].role = .y
        state.tables[tid]?.columns[1].values = .number(s.y)

        let tbl = state.tables[tid]!
        var fig = Figure(id: UUID(), name: "S03")
        fig.layers[0].bottom.title = "Time (s)"
        fig.layers[0].left.title = "Signal (mV)"
        let ser = Series(
            id: UUID(), label: "Measured", kind: .scatter,
            source: .columns(
                table: tid, x: tbl.columns[0].id, y: tbl.columns[1].id,
                xError: nil, yError: nil, extra: []))
        fig.layers[0].series.append(ser)

        let scene = SceneBuilder.build(fig, data: state)
        let pdfData = FigureExport.pdf(scene)
        let doc = try #require(PDFDocument(data: pdfData))
        let text = try #require(doc.string)
        #expect(text.contains("Time (s)"))
        #expect(text.contains("Signal (mV)"))
        #expect(text.contains("0"))
        #expect(text.contains("10"))
    }

    @Test func defaultFigurePngAt300DpiHas1800By1350Pixels() throws {
        let state = ProjectState()
        let fig = Figure(id: UUID(), name: "Default")
        let scene = SceneBuilder.build(fig, data: state)
        let pngData = FigureExport.png(scene, dpi: 300)
        let src = try #require(CGImageSourceCreateWithData(pngData as CFData, nil))
        let img = try #require(CGImageSourceCreateImageAtIndex(src, 0, nil))
        #expect(img.width == 1800)
        #expect(img.height == 1350)
    }
}

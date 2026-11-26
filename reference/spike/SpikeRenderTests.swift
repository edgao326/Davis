import Testing
import Foundation
import ImageIO
@testable import SpikeRender

@Test func rendersPDFAndPNG() throws {
    let tmp = FileManager.default.temporaryDirectory
    let pdf = tmp.appendingPathComponent("spike-figure.pdf")
    let png = tmp.appendingPathComponent("spike-figure.png")

    try SpikeRender.writePDF(to: pdf)
    try SpikeRender.writePNG(to: png, scale: 2)

    let pdfSize = try #require(try FileManager.default.attributesOfItem(atPath: pdf.path)[.size] as? Int)
    let pngSize = try #require(try FileManager.default.attributesOfItem(atPath: png.path)[.size] as? Int)
    #expect(pdfSize > 1000)
    #expect(pngSize > 1000)

    let src = try #require(CGImageSourceCreateWithURL(png as CFURL, nil))
    let props = try #require(CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any])
    #expect(props[kCGImagePropertyPixelWidth as String] as? Int == 800)
    #expect(props[kCGImagePropertyPixelHeight as String] as? Int == 600)
}

@Test func measuresTextWidth() {
    #expect(SpikeRender.textWidth("Amplitude (a.u.)", fontName: "Helvetica", size: 10) > 0)
}

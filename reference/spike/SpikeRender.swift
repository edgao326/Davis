import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers
import Foundation

public enum SpikeRender {
    public static let figureSize = CGSize(width: 400, height: 300)
    public static let label = "Amplitude (a.u.)"

    private static let polylinePoints: [CGPoint] = [
        CGPoint(x: 50, y: 40),
        CGPoint(x: 120, y: 90),
        CGPoint(x: 190, y: 60),
        CGPoint(x: 260, y: 180),
        CGPoint(x: 330, y: 140),
        CGPoint(x: 370, y: 220),
    ]

    public static func drawFigure(in ctx: CGContext, size: CGSize = figureSize) {
        // white background
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: size))

        // axes rectangle, 1 pt black
        let axes = CGRect(x: 40, y: 30, width: size.width - 60, height: size.height - 70)
        ctx.setStrokeColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        ctx.setLineWidth(1)
        ctx.stroke(axes)

        // red polyline (scaled to fit axes)
        ctx.saveGState()
        ctx.translateBy(x: 0, y: 30)
        ctx.setStrokeColor(CGColor(red: 0.9, green: 0.1, blue: 0.1, alpha: 1))
        ctx.setLineWidth(1.5)
        ctx.beginPath()
        for (i, p) in polylinePoints.enumerated() {
            if i == 0 { ctx.move(to: p) } else { ctx.addLine(to: p) }
        }
        ctx.strokePath()
        ctx.restoreGState()

        // axis label via CoreText (draws with a bottom-left origin)
        let font = CTFontCreateWithName("Helvetica" as CFString, 10, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 0, green: 0, blue: 0, alpha: 1),
        ]
        let astr = NSAttributedString(string: label, attributes: attrs)
        let line = CTLineCreateWithAttributedString(astr)
        ctx.textMatrix = .identity
        ctx.textPosition = CGPoint(x: 50, y: 12)
        CTLineDraw(line, ctx)
    }

    public static func writePDF(to url: URL) throws {
        var mediaBox = CGRect(origin: .zero, size: figureSize)
        guard let ctx = CGContext(url as CFURL, mediaBox: &mediaBox, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        ctx.beginPDFPage(nil as CFDictionary?)
        drawFigure(in: ctx)
        ctx.endPDFPage()
        ctx.closePDF()
    }

    public static func writePNG(to url: URL, scale: CGFloat = 2) throws {
        let pixelSize = CGSize(width: figureSize.width * scale, height: figureSize.height * scale)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(
            data: nil,
            width: Int(pixelSize.width),
            height: Int(pixelSize.height),
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw CocoaError(.fileWriteUnknown)
        }
        ctx.scaleBy(x: scale, y: scale)
        drawFigure(in: ctx)
        guard let image = ctx.makeImage() else {
            throw CocoaError(.fileWriteUnknown)
        }
        guard let dest = CGImageDestinationCreateWithURL(
            url as CFURL, UTType.png.identifier as CFString, 1, nil
        ) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(dest, image, nil)
        if !CGImageDestinationFinalize(dest) {
            throw CocoaError(.fileWriteUnknown)
        }
    }

    /// Typographic (advance) width of a string for a CoreText font name/size.
    public static func textWidth(_ string: String, fontName: String, size: CGFloat) -> Double {
        let font = CTFontCreateWithName(fontName as CFString, size, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
        ]
        let astr = NSAttributedString(string: string, attributes: attrs)
        let line = CTLineCreateWithAttributedString(astr)
        return CTLineGetTypographicBounds(line, nil, nil, nil)
    }
}

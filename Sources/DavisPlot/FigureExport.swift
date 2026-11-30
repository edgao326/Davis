import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Exports a `Scene` to vector PDF, raster PNG, or vector SVG (architecture §11, part-3 M1).
public enum FigureExport {
    public static func pdf(_ scene: Scene) -> Data {
        let data = NSMutableData()
        var mediaBox = CGRect(origin: .zero, size: scene.size)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
            let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil)
        else { return Data() }
        ctx.beginPDFPage(nil as CFDictionary?)
        CGSceneRenderer.draw(scene, in: ctx)
        ctx.endPDFPage()
        ctx.closePDF()
        return data as Data
    }

    public static func png(_ scene: Scene, dpi: Double = 300, transparent: Bool = false) -> Data {
        let scale = CGFloat(max(1, dpi) / 72.0)
        guard dpi.isFinite,
            let width = Int(exactly: max(1, (scene.size.width * scale).rounded())),
            let height = Int(exactly: max(1, (scene.size.height * scale).rounded())),
            scene.size.width.isFinite, scene.size.height.isFinite,
            width <= 64_000_000 / height,
            let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
            let ctx = CGContext(
                data: nil, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return Data() }
        ctx.scaleBy(x: scale, y: scale)
        CGSceneRenderer.draw(scene, in: ctx, skipBackground: transparent)
        guard let image = ctx.makeImage() else { return Data() }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(
            out as CFMutableData, UTType.png.identifier as CFString, 1, nil
        ) else { return Data() }
        let props: [CFString: Any] = [
            kCGImagePropertyDPIWidth: dpi,
            kCGImagePropertyDPIHeight: dpi,
        ]
        CGImageDestinationAddImage(dest, image, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return Data() }
        return out as Data
    }

    public static func svg(_ scene: Scene) -> String {
        SVGSceneWriter.write(scene)
    }
}

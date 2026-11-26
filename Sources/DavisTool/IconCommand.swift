import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Generates `AppIcon.iconset` using Core Graphics (docs/plan/part-4-learn-python-release.md M8):
/// a white rounded square (macOS icon shape, no gloss), an ink L-shaped axis,
/// and one blue (`#0072B2`) curve with three points at all 10 required iconset sizes.
enum IconCommand {
    private static let sizes: [(name: String, px: Int)] = [
        ("icon_16x16.png", 16),
        ("icon_16x16@2x.png", 32),
        ("icon_32x32.png", 32),
        ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128),
        ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256),
        ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512),
        ("icon_512x512@2x.png", 1024),
    ]

    static func run(_ args: [String]) {
        guard let i = args.firstIndex(of: "--out"), i + 1 < args.count else {
            fail("usage: DavisTool make-icon --out <AppIcon.iconset>")
        }
        let outDir = URL(fileURLWithPath: args[i + 1], isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
            for item in sizes {
                let data = renderIcon(px: item.px)
                try data.write(to: outDir.appendingPathComponent(item.name))
            }
            print("Wrote \(sizes.count) icon PNGs to \(outDir.path)")
        } catch {
            fail("make-icon: \(error)")
        }
    }

    private static func renderIcon(px: Int) -> Data {
        let s = CGFloat(px)
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            fail("make-icon: could not create CGContext")
        }
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        // macOS icon inset (~9.5% margin) + continuous rounded-square corner (~22.5% of box)
        let inset = s * 0.095
        let box = CGRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
        let radius = box.width * 0.225
        let bgPath = CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil)

        // Subtle drop shadow + flat paper-white fill (no gloss)
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -s * 0.015),
            blur: s * 0.035,
            color: CGColor(gray: 0, alpha: 0.22))
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.addPath(bgPath)
        ctx.fillPath()
        ctx.restoreGState()

        // Crisp hairline border
        ctx.setStrokeColor(CGColor(gray: 0.84, alpha: 1))
        ctx.setLineWidth(max(1, s * 0.008))
        ctx.addPath(bgPath)
        ctx.strokePath()

        // Ink L-shaped axis (#1C1C1E)
        let axLeft = box.minX + box.width * 0.22
        let axBottom = box.minY + box.height * 0.24
        let axRight = box.maxX - box.width * 0.18
        let axTop = box.maxY - box.height * 0.20

        ctx.setStrokeColor(CGColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1))
        ctx.setLineWidth(max(1.2, s * 0.034))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: axLeft, y: axTop))
        ctx.addLine(to: CGPoint(x: axLeft, y: axBottom))
        ctx.addLine(to: CGPoint(x: axRight, y: axBottom))
        ctx.strokePath()

        // Blue (#0072B2) smooth curve + three data points
        let blue = CGColor(red: 0.0, green: 114.0 / 255.0, blue: 178.0 / 255.0, alpha: 1.0)
        let w = axRight - axLeft
        let h = axTop - axBottom
        let p0 = CGPoint(x: axLeft + w * 0.14, y: axBottom + h * 0.24)
        let p1 = CGPoint(x: axLeft + w * 0.50, y: axBottom + h * 0.72)
        let p2 = CGPoint(x: axLeft + w * 0.86, y: axBottom + h * 0.44)

        ctx.setStrokeColor(blue)
        ctx.setLineWidth(max(1.4, s * 0.042))
        ctx.beginPath()
        ctx.move(to: p0)
        ctx.addCurve(
            to: p1,
            control1: CGPoint(x: p0.x + w * 0.14, y: p0.y + h * 0.36),
            control2: CGPoint(x: p1.x - w * 0.14, y: p1.y))
        ctx.addCurve(
            to: p2,
            control1: CGPoint(x: p1.x + w * 0.14, y: p1.y),
            control2: CGPoint(x: p2.x - w * 0.14, y: p2.y - h * 0.12))
        ctx.strokePath()

        // Three circles on the curve
        let dotR = max(1.6, s * 0.056)
        ctx.setFillColor(blue)
        for pt in [p0, p1, p2] {
            let dotRect = CGRect(x: pt.x - dotR, y: pt.y - dotR, width: 2 * dotR, height: 2 * dotR)
            ctx.fillEllipse(in: dotRect)
        }

        guard let img = ctx.makeImage() else { fail("make-icon: makeImage failed") }
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            fail("make-icon: CGImageDestination failed")
        }
        CGImageDestinationAddImage(dest, img, nil)
        CGImageDestinationFinalize(dest)
        return data as Data
    }
}

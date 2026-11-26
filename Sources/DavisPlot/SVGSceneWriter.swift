import CoreGraphics
import DavisCore
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Writes a `Scene` as a standalone SVG 1.1 document (part-3 M1, architecture §11).
/// Text remains `<text>` with `<tspan>` for styled/shifted runs; images are embedded PNG data URIs.
public enum SVGSceneWriter {
    public static func write(_ scene: Scene) -> String {
        let w = fmt(scene.size.width)
        let h = fmt(scene.size.height)
        var defs: [String] = []
        var body: [String] = []
        var clipIndex = 0

        for item in scene.items {
            var clipAttr = ""
            if let clip = item.clip {
                clipIndex += 1
                let clipID = "clip\(clipIndex)"
                let cy = scene.size.height - clip.maxY
                defs.append(
                    "<clipPath id=\"\(clipID)\"><rect x=\"\(fmt(clip.minX))\" y=\"\(fmt(cy))\" "
                        + "width=\"\(fmt(clip.width))\" height=\"\(fmt(clip.height))\"/></clipPath>")
                clipAttr = " clip-path=\"url(#\(clipID))\""
            }

            switch item.shape {
            case .path(let path):
                let d = svgPathData(path, pageHeight: scene.size.height)
                guard !d.isEmpty else { continue }
                let fillAttr = item.fill.map { cssColor($0) } ?? "none"
                let fillOpacity = item.fill.map { $0.alpha < 0.999 ? " fill-opacity=\"\(fmt($0.alpha))\"" : "" } ?? ""
                var strokeAttrs = " stroke=\"none\""
                if let s = item.stroke, s.width > 0 {
                    strokeAttrs = " stroke=\"\(cssColor(s.color))\" stroke-width=\"\(fmt(s.width))\""
                    if s.color.alpha < 0.999 {
                        strokeAttrs += " stroke-opacity=\"\(fmt(s.color.alpha))\""
                    }
                    let dash = CGSceneRenderer.dashPattern(s.dash)
                    if !dash.isEmpty {
                        strokeAttrs += " stroke-dasharray=\"\(dash.map { fmt($0) }.joined(separator: ","))\""
                    }
                    strokeAttrs += " stroke-linejoin=\"\(svgJoin(s.lineJoin))\" stroke-linecap=\"\(svgCap(s.lineCap))\""
                }
                body.append("<path d=\"\(d)\" fill=\"\(fillAttr)\"\(fillOpacity)\(strokeAttrs)\(clipAttr)/>")

            case .text(let block, let anchor, let alignment, let angle):
                guard !block.isEmpty else { continue }
                body.append(
                    svgText(
                        block, anchor: anchor, alignment: alignment, angle: angle,
                        pageHeight: scene.size.height, clipAttr: clipAttr))

            case .image(let cgImage, let rect):
                if let b64 = pngBase64(cgImage) {
                    let sy = scene.size.height - rect.maxY
                    body.append(
                        "<image x=\"\(fmt(rect.minX))\" y=\"\(fmt(sy))\" "
                            + "width=\"\(fmt(rect.width))\" height=\"\(fmt(rect.height))\" "
                            + "image-rendering=\"pixelated\" href=\"data:image/png;base64,\(b64)\"\(clipAttr)/>")
                }
            }
        }

        var out = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        out += "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(w)\" height=\"\(h)\" viewBox=\"0 0 \(w) \(h)\">\n"
        if !defs.isEmpty {
            out += "<defs>\n" + defs.joined(separator: "\n") + "\n</defs>\n"
        }
        out += body.joined(separator: "\n")
        out += "\n</svg>\n"
        return out
    }

    private static func svgPathData(_ path: ScenePath, pageHeight: CGFloat) -> String {
        var parts: [String] = []
        func pt(_ p: CGPoint) -> String { "\(fmt(p.x)) \(fmt(pageHeight - p.y))" }
        for cmd in path.commands {
            switch cmd {
            case .move(let p): parts.append("M \(pt(p))")
            case .line(let p): parts.append("L \(pt(p))")
            case .curve(let cp1, let cp2, let to):
                parts.append("C \(pt(cp1)) \(pt(cp2)) \(pt(to))")
            case .close: parts.append("Z")
            }
        }
        return parts.joined(separator: " ")
    }

    private static func svgText(
        _ block: TextBlock, anchor: CGPoint, alignment: TextAlignment, angle: Double,
        pageHeight: CGFloat, clipAttr: String
    ) -> String {
        let metrics = TextMeasurer.measure(block)
        let sx = anchor.x
        let sy = pageHeight - anchor.y
        let dy: CGFloat
        switch alignment.vertical {
        case .baseline: dy = 0
        case .middle: dy = CGFloat(metrics.ascent - metrics.descent) / 2
        case .top: dy = CGFloat(metrics.ascent)
        case .bottom: dy = -CGFloat(metrics.descent)
        }
        let textAnchor: String
        switch alignment.horizontal {
        case .leading: textAnchor = "start"
        case .center: textAnchor = "middle"
        case .trailing: textAnchor = "end"
        }
        let deg = -angle * 180 / .pi
        let transform = abs(deg) > 1e-6
            ? " transform=\"rotate(\(fmt(deg)) \(fmt(sx)) \(fmt(sy)))\""
            : ""
        let family = xmlEscape(block.fontFamily)
        let fill = cssColor(block.color)

        var spans = ""
        for run in block.runs where !run.text.isEmpty {
            var attrs = "font-size=\"\(fmt(run.fontSize))\""
            if run.bold { attrs += " font-weight=\"bold\"" }
            if run.italic { attrs += " font-style=\"italic\"" }
            if abs(run.baselineShift) > 1e-6 {
                attrs += " baseline-shift=\"\(fmt(run.baselineShift))\""
            }
            spans += "<tspan \(attrs)>\(xmlEscape(run.text))</tspan>"
        }
        return "<text x=\"\(fmt(sx))\" y=\"\(fmt(sy + dy))\" font-family=\"\(family)\" "
            + "fill=\"\(fill)\" text-anchor=\"\(textAnchor)\"\(transform)\(clipAttr)>\(spans)</text>"
    }

    private static func pngBase64(_ image: CGImage) -> String? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(
            data as CFMutableData, UTType.png.identifier as CFString, 1, nil
        ) else { return nil }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return (data as Data).base64EncodedString()
    }

    private static func cssColor(_ c: RGBA) -> String {
        let r = min(255, max(0, Int((c.red * 255).rounded())))
        let g = min(255, max(0, Int((c.green * 255).rounded())))
        let b = min(255, max(0, Int((c.blue * 255).rounded())))
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    private static func svgJoin(_ join: CGLineJoin) -> String {
        switch join {
        case .miter: return "miter"
        case .bevel: return "bevel"
        default: return "round"
        }
    }

    private static func svgCap(_ cap: CGLineCap) -> String {
        switch cap {
        case .round: return "round"
        case .square: return "square"
        default: return "butt"
        }
    }

    private static func xmlEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static func fmt(_ v: Double) -> String {
        let clean = abs(v) < 1e-9 ? 0.0 : v
        var s = String(format: "%.3f", clean)
        if s.contains(".") {
            while s.last == "0" { s.removeLast() }
            if s.last == "." { s.removeLast() }
        }
        return s
    }

    private static func fmt(_ v: CGFloat) -> String { fmt(Double(v)) }
}

import CoreGraphics
import DavisCore
import Foundation

/// Perceptually uniform and diverging colour maps copied verbatim from
/// `reference/numerics/colormaps.json` (17 evenly spaced sRGB stops per map, part-3 M4).
public enum ColorMaps {
    public static let allNames: [String] = ["viridis", "magma", "cividis", "gray", "blueRed"]

    public static let stopsHex: [String: [String]] = [
        "viridis": [
            "#440154", "#48186A", "#472D7B", "#424086", "#3B528B", "#33638D",
            "#2C728E", "#26828E", "#21918C", "#1FA088", "#28AE80", "#3FBC73",
            "#5EC962", "#84D44B", "#ADDC30", "#D8E219", "#FDE725",
        ],
        "magma": [
            "#000004", "#0A0822", "#1D1147", "#36106B", "#51127C", "#6A1C81",
            "#832681", "#9C2E7F", "#B73779", "#D0416F", "#E75263", "#F56B5C",
            "#FC8961", "#FEA772", "#FEC488", "#FDE2A3", "#FCFDBF",
        ],
        "cividis": [
            "#00224E", "#002E6A", "#1A386F", "#32436D", "#434E6C", "#535A6D",
            "#61656F", "#6F7073", "#7D7C78", "#8C8878", "#9B9476", "#ABA072",
            "#BCAE6C", "#CDBB63", "#DEC958", "#F0D846", "#FEE838",
        ],
        "gray": [
            "#000000", "#101010", "#202020", "#303030", "#404040", "#505050",
            "#606060", "#707070", "#808080", "#909090", "#A0A0A0", "#B0B0B0",
            "#C0C0C0", "#D0D0D0", "#E0E0E0", "#F0F0F0", "#FFFFFF",
        ],
        "blueRed": [
            "#053061", "#175290", "#2A71B2", "#3F8EC0", "#6BACD1", "#9BC9E0",
            "#C2DDEC", "#E0ECF3", "#F7F6F6", "#FBE5D8", "#FBCCB4", "#F5AA89",
            "#E48066", "#D05548", "#BA2832", "#930E26", "#67001F",
        ],
    ]

    public static func stops(named name: String) -> [RGBA] {
        let hexList = stopsHex[name] ?? stopsHex["viridis"] ?? ["#000000", "#FFFFFF"]
        return hexList.compactMap { RGBA(hex: $0) }
    }

    /// Evaluates the colour map at `t` in `0...1` with linear sRGB interpolation between
    /// the 17 stops (`t = 0, 0.5, 1` return stops `0, 8, 16`).
    public static func color(named name: String, t: Double) -> RGBA {
        let s = stops(named: name)
        guard s.count >= 2 else { return s.first ?? .black }
        let clamped = min(1.0, max(0.0, t.isFinite ? t : 0.0))
        let pos = clamped * Double(s.count - 1)
        let lo = Int(floor(pos))
        let hi = min(s.count - 1, lo + 1)
        let f = pos - Double(lo)
        let a = s[lo]
        let b = s[hi]
        return RGBA(
            a.red + (b.red - a.red) * f,
            a.green + (b.green - a.green) * f,
            a.blue + (b.blue - a.blue) * f,
            1.0)
    }

    /// Builds a `CGImage` for `matrix` (`columns × rows`) with row 0 ("row 1") placed at
    /// the bottom of the image (buffer row `rows - 1`), so `CGContext.draw` places row 1
    /// at `y = yFrom` and column 1 at `x = xFrom` (part-3 M4).
    public static func image(
        for matrix: Matrix,
        mapName: String,
        minOverride: Double? = nil,
        maxOverride: Double? = nil,
        quantizedLevels: Int? = nil
    ) -> (image: CGImage, min: Double, max: Double)? {
        let rows = matrix.rows
        let cols = matrix.columns
        guard rows > 0, cols > 0, matrix.values.count / cols == rows,
            matrix.values.count % cols == 0, matrix.values.count <= Int.max / 4,
            minOverride?.isFinite != false, maxOverride?.isFinite != false
        else { return nil }

        let s = stops(named: mapName)
        guard s.count >= 2 else { return nil }
        let stopCountMinus1 = Double(max(1, s.count - 1))
        var zMin = minOverride ?? Double.infinity
        var zMax = maxOverride ?? -Double.infinity
        if minOverride == nil || maxOverride == nil {
            for v in matrix.values where v.isFinite {
                if minOverride == nil && v < zMin { zMin = v }
                if maxOverride == nil && v > zMax { zMax = v }
            }
            if !zMin.isFinite { zMin = 0 }
            if !zMax.isFinite { zMax = 1 }
        }
        let span = zMax > zMin ? (zMax - zMin) : 1.0
        let invSpan = 1.0 / span

        var bytes = [UInt8](repeating: 0, count: rows * cols * 4)
        for r in 0..<rows {
            // CGContext draws buffer row 0 at top and row (rows - 1) at bottom.
            // Matrix row 0 lies at yFrom (bottom when yFrom < yTo).
            let bufRow = rows - 1 - r
            let srcRowOff = r * cols
            let dstRowOff = bufRow * cols * 4
            for c in 0..<cols {
                let v = matrix.values[srcRowOff + c]
                let idx = dstRowOff + c * 4
                if !v.isFinite {
                    bytes[idx] = 255
                    bytes[idx + 1] = 255
                    bytes[idx + 2] = 255
                    bytes[idx + 3] = 0
                    continue
                }
                var t: Double
                if !span.isFinite {
                    t = (v / 2 - zMin / 2) / (zMax / 2 - zMin / 2)
                } else if !invSpan.isFinite {
                    t = (v - zMin) / span
                } else {
                    t = (v - zMin) * invSpan
                }
                t = t.isNaN ? 0 : min(1, max(0, t))
                if let levels = quantizedLevels, levels > 0 {
                    let bands = Double(levels) + 1
                    let band = min(Double(levels), floor(t * bands))
                    t = band / Double(levels)
                }
                let pos = t * stopCountMinus1
                let lo = Int(pos)
                let hi = min(s.count - 1, lo + 1)
                let f = pos - Double(lo)
                let a = s[lo]
                let b = s[hi]
                let red = a.red + (b.red - a.red) * f
                let green = a.green + (b.green - a.green) * f
                let blue = a.blue + (b.blue - a.blue) * f
                bytes[idx] = UInt8(min(255, max(0, Int((red * 255).rounded()))))
                bytes[idx + 1] = UInt8(min(255, max(0, Int((green * 255).rounded()))))
                bytes[idx + 2] = UInt8(min(255, max(0, Int((blue * 255).rounded()))))
                bytes[idx + 3] = 255
            }
        }
        guard let cg = makeRGBAImage(bytes: bytes, width: cols, height: rows) else { return nil }
        return (cg, zMin, zMax)
    }

    public static func colorBarImage(mapName: String, height: Int = 256) -> CGImage? {
        let h = max(2, height)
        guard h <= 1_000_000 else { return nil }
        var bytes = [UInt8](repeating: 0, count: h * 4)
        for row in 0..<h {
            // Buffer row 0 = top = t=1; row h-1 = bottom = t=0.
            let t = 1.0 - Double(row) / Double(h - 1)
            let col = color(named: mapName, t: t)
            let idx = row * 4
            bytes[idx] = UInt8(min(255, max(0, Int((col.red * 255).rounded()))))
            bytes[idx + 1] = UInt8(min(255, max(0, Int((col.green * 255).rounded()))))
            bytes[idx + 2] = UInt8(min(255, max(0, Int((col.blue * 255).rounded()))))
            bytes[idx + 3] = 255
        }
        return makeRGBAImage(bytes: bytes, width: 1, height: h)
    }

    private static func makeRGBAImage(bytes: [UInt8], width: Int, height: Int) -> CGImage? {
        let data = Data(bytes)
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent)
    }
}

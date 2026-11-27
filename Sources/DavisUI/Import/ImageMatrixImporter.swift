import AppKit
import CoreGraphics
import DavisCore
import Foundation
import ImageIO

/// Pixel channel extracted when importing a raster image into a matrix.
public enum ImageChannel: String, CaseIterable, Identifiable {
    case luminance
    case red
    case green
    case blue
    case alpha

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .luminance: String(localized: "Luminance (grayscale)")
        case .red: String(localized: "Red")
        case .green: String(localized: "Green")
        case .blue: String(localized: "Blue")
        case .alpha: String(localized: "Alpha")
        }
    }
}

/// Numeric scale for imported pixel intensities.
public enum ImageScale: String, CaseIterable, Identifiable {
    case byte255
    case unit

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .byte255: String(localized: "0 to 255")
        case .unit: String(localized: "0 to 1")
        }
    }
}

public enum ImageMatrixError: Error, LocalizedError, Equatable {
    case unreadableImage
    case emptyImage

    public var errorDescription: String? {
        switch self {
        case .unreadableImage:
            String(localized: "Could not read the image file.")
        case .emptyImage:
            String(localized: "The image has no pixels.")
        }
    }
}

/// Decoded pixel matrix ready to insert into a `ProjectState`.
public struct DecodedImageMatrix: Equatable {
    public var name: String
    public var rows: Int
    public var columns: Int
    public var values: [Double]

    public init(name: String, rows: Int, columns: Int, values: [Double]) {
        self.name = name
        self.rows = rows
        self.columns = columns
        self.values = values
    }

    /// Inserts this decoded matrix into `state` and returns its new UUID.
    public func apply(to state: inout ProjectState) throws -> UUID {
        let id = try state.addMatrix(name: name, rows: rows, columns: columns)
        guard var matrix = state.matrices[id] else { return id }
        matrix.values = values
        matrix.xFrom = 1
        matrix.xTo = Double(columns)
        matrix.yFrom = 1
        matrix.yTo = Double(rows)
        matrix.revision += 1
        state.matrices[id] = matrix
        return id
    }
}

/// Decodes PNG, JPEG, TIFF, HEIC, GIF, BMP, or WebP images into numeric matrices.
public enum ImageMatrixImporter {
    public static func decode(
        url: URL,
        channel: ImageChannel = .luminance,
        scale: ImageScale = .byte255
    ) throws -> DecodedImageMatrix {
        guard let data = try? Data(contentsOf: url) else {
            throw ImageMatrixError.unreadableImage
        }
        let base = url.deletingPathExtension().lastPathComponent
        let name = base.isEmpty ? "Image" : base
        return try decode(data: data, name: name, channel: channel, scale: scale)
    }

    public static func decode(
        data: Data,
        name: String,
        channel: ImageChannel = .luminance,
        scale: ImageScale = .byte255
    ) throws -> DecodedImageMatrix {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else {
            throw ImageMatrixError.unreadableImage
        }
        return try decode(cgImage: cgImage, name: name, channel: channel, scale: scale)
    }

    public static func decode(
        cgImage: CGImage,
        name: String,
        channel: ImageChannel = .luminance,
        scale: ImageScale = .byte255
    ) throws -> DecodedImageMatrix {
        let width = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0 else {
            throw ImageMatrixError.emptyImage
        }

        let bytesPerRow = width * 4
        var rgba = [UInt8](repeating: 0, count: height * bytesPerRow)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue

        guard let context = CGContext(
            data: &rgba,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            throw ImageMatrixError.unreadableImage
        }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        let factor = scale == .unit ? (1.0 / 255.0) : 1.0
        var values = [Double](repeating: 0, count: width * height)
        for i in 0..<(width * height) {
            let offset = i * 4
            let a = Double(rgba[offset + 3])
            // Un-premultiply RGB when alpha is nonzero so colors stay exact.
            let unpremul = a > 0 && a < 255 ? (255.0 / a) : 1.0
            let r = min(255.0, Double(rgba[offset]) * unpremul)
            let g = min(255.0, Double(rgba[offset + 1]) * unpremul)
            let b = min(255.0, Double(rgba[offset + 2]) * unpremul)
            let raw: Double
            switch channel {
            case .luminance:
                raw = 0.2126 * r + 0.7152 * g + 0.0722 * b
            case .red:
                raw = r
            case .green:
                raw = g
            case .blue:
                raw = b
            case .alpha:
                raw = a
            }
            values[i] = raw * factor
        }

        return DecodedImageMatrix(name: name, rows: height, columns: width, values: values)
    }
}

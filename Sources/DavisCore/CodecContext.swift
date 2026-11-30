import Foundation

/// Carries `data/<uuid>.*` payloads between `ProjectCodec` (DavisIO) and the
/// Codable implementations of `Column` and `Matrix` through `userInfo`. When a
/// box is present, columns and matrices encode their values as
/// `{"kind","file","count"}` references and decode them from `files`;
/// a missing file leaves the values empty and adds a warning.
public final class CodecDataFiles {
    public var files: [String: Data]
    public var warnings: [String] = []

    public init(files: [String: Data] = [:]) {
        self.files = files
    }

    /// Raw little-endian IEEE-754 doubles.
    public static func doublesData(_ values: [Double]) -> Data {
        var data = Data(count: values.count * 8)
        data.withUnsafeMutableBytes { buffer in
            guard let out = buffer.baseAddress?.assumingMemoryBound(to: Double.self)
            else { return }
            for (index, value) in values.enumerated() { out[index] = value }
        }
        return data
    }

    public static func doubles(_ data: Data, count: Int) -> [Double]? {
        guard count >= 0, count <= data.count / MemoryLayout<Double>.size else { return nil }
        return data.withUnsafeBytes { buffer -> [Double]? in
            guard let source = buffer.baseAddress?.assumingMemoryBound(to: Double.self)
            else { return nil }
            return (0..<count).map { source[$0] }
        }
    }
}

public enum DavisCodecContext {
    static let filesKeyName = "dev.davis.dataFiles"
    public static var filesKey: CodingUserInfoKey? {
        CodingUserInfoKey(rawValue: filesKeyName)
    }
}

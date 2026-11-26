import Foundation

public enum SpikeResources {
    /// Locates the SwiftPM resource bundle for SpikeUI.
    /// Inside a hand-assembled .app the bundle is copied to Contents/Resources,
    /// so look there first (trying the known generated names, then any
    /// `*_SpikeUI.bundle`), then fall back to `Bundle.module`.
    public static var bundle: Bundle {
        if let resourceDir = Bundle.main.resourceURL,
           let names = try? FileManager.default.contentsOfDirectory(atPath: resourceDir.path) {
            for name in names where name.hasSuffix("_SpikeUI.bundle") {
                if let b = Bundle(url: resourceDir.appendingPathComponent(name)) {
                    return b
                }
            }
        }
        return Bundle.module
    }
}

import Foundation

public enum Resources {
    /// The DavisUI resource bundle: inside the .app it sits in Contents/Resources;
    /// when run from the build folder SwiftPM's own lookup is used.
    public static var bundle: Bundle {
        if let dir = Bundle.main.resourceURL,
            let b = Bundle(url: dir.appendingPathComponent("Davis_DavisUI.bundle"))
        {
            return b
        }
        return Bundle.module
    }

    /// The bundled operation manual (PDF rendered from docs/manual by Scripts/manual.sh).
    public static var operationManualURL: URL? {
        for sub in ["Manual", "Resources/Manual"] {
            if let url = bundle.url(
                forResource: "Davis-Operation-Manual", withExtension: "pdf", subdirectory: sub)
            {
                return url
            }
        }
        return nil
    }
}

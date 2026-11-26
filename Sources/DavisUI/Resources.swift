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
}

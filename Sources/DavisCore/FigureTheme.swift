import Foundation

public struct FigureTheme: Codable, Equatable {
    public var name: String; public var colors: [RGBA]; public var symbols: [SymbolShape]; public var lineWidth=1.0; public var fontFamily="Helvetica Neue"; public var baseFontSize=10.0
    public init(name: String, colors: [RGBA], symbols: [SymbolShape]) { self.name=name; self.colors=colors; self.symbols=symbols }
    public static let standard = FigureTheme(name: "Standard", colors: [RGBA(0,0.45,0.7),RGBA(0.85,0.35,0.1),RGBA(0,0.6,0.45),RGBA(0.65,0.2,0.6),RGBA(0.9,0.7,0),RGBA(0.5,0.5,0.5)], symbols: [.circle,.square,.diamond,.triangle,.cross,.plus])
    public static let monochrome = FigureTheme(name: "Monochrome", colors: [RGBA.black], symbols: [.circle,.square,.diamond,.triangle,.cross,.plus])
    public static let print = FigureTheme(name: "Print", colors: [RGBA(0,0,0),RGBA(0.35,0.35,0.35),RGBA(0.65,0.65,0.65)], symbols: [.circle,.square,.diamond])
    public static let bright = FigureTheme(name: "Bright", colors: [RGBA(0.1,0.5,1),RGBA(1,0.2,0.1),RGBA(0.1,0.75,0.25),RGBA(0.8,0.1,0.9)], symbols: [.circle,.square,.diamond,.triangle])
    public static let builtins = [standard, monochrome, print, bright]
    public static let sizePresets: [(name: String, width: Double, height: Double)] = [
        ("Screen",640,480),("Single column",252,189),("One and a half columns",378,252),("Double column",504,378),("Square",360,360),("Presentation",720,405)
    ]
}

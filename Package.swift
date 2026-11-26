// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "Davis",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "DavisNumerics"),
        .target(name: "DavisFormula", dependencies: ["DavisNumerics"]),
        .target(name: "DavisCore", dependencies: ["DavisFormula", "DavisNumerics"]),
        .target(name: "DavisIO", dependencies: ["DavisCore", "DavisFormula"]),
        .target(name: "DavisPlot", dependencies: ["DavisCore", "DavisFormula", "DavisNumerics"]),
        .target(name: "DavisUI",
                dependencies: ["DavisCore", "DavisIO", "DavisPlot", "DavisFormula", "DavisNumerics"],
                resources: [.copy("Resources")]),
        .executableTarget(name: "DavisApp", dependencies: ["DavisUI"]),
        .executableTarget(
            name: "DavisTool",
            dependencies: ["DavisCore", "DavisIO", "DavisPlot", "DavisFormula", "DavisNumerics", "DavisUI"]),
        .target(name: "DavisTestSupport", dependencies: [], path: "Tests/Support",
                exclude: ["numeric-goldens.json", "legacy"]),
        .testTarget(name: "DavisNumericsTests", dependencies: ["DavisNumerics", "DavisTestSupport"]),
        .testTarget(name: "DavisFormulaTests", dependencies: ["DavisFormula", "DavisTestSupport"]),
        .testTarget(name: "DavisCoreTests", dependencies: ["DavisCore", "DavisTestSupport"]),
        .testTarget(name: "DavisIOTests", dependencies: ["DavisIO", "DavisTestSupport"]),
        .testTarget(name: "DavisPlotTests", dependencies: ["DavisPlot", "DavisTestSupport"]),
        .testTarget(name: "DavisUITests", dependencies: ["DavisUI", "DavisTestSupport"]),
    ],
    swiftLanguageModes: [.v5]
)

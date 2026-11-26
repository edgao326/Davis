// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Spike",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "SpikeCore", targets: ["SpikeCore"]),
        .library(name: "SpikeRender", targets: ["SpikeRender"]),
        .library(name: "SpikeUI", targets: ["SpikeUI"]),
        .executable(name: "SpikeApp", targets: ["SpikeApp"]),
    ],
    targets: [
        .target(name: "SpikeCore"),
        .target(name: "SpikeRender", dependencies: ["SpikeCore"]),
        .target(
            name: "SpikeUI",
            dependencies: ["SpikeCore", "SpikeRender"],
            resources: [.process("Resources")]
        ),
        .executableTarget(name: "SpikeApp", dependencies: ["SpikeCore", "SpikeRender", "SpikeUI"]),
        .testTarget(name: "SpikeCoreTests", dependencies: ["SpikeCore"]),
        .testTarget(name: "SpikeRenderTests", dependencies: ["SpikeRender"]),
    ],
    swiftLanguageModes: [.v5]
)

// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "StarStageKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SkyCore", targets: ["SkyCore"]),
        .library(name: "SkyUI", targets: ["SkyUI"]),
    ],
    targets: [
        // Astronomy only: no UI, so it can be tested on the Mac.
        .target(name: "SkyCore", resources: [.process("Resources")]),
        .target(name: "SkyUI", dependencies: ["SkyCore"]),
        // Draws the screens to PNG files on the Mac, for checking looks without a phone.
        .executableTarget(name: "RenderPreviews", dependencies: ["SkyUI", "SkyCore"]),
        .testTarget(name: "SkyCoreTests", dependencies: ["SkyCore", "SkyUI"]),
    ]
)

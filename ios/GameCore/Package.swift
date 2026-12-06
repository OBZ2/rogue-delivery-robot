// swift-tools-version: 5.9
import PackageDescription

// Pure-Swift port of prototype/sim. No UIKit/SpriteKit imports: all game rules
// live here so they can be unit-tested on the Mac and reused by any front end.
let package = Package(
    name: "GameCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "GameCore", targets: ["GameCore"]),
    ],
    targets: [
        .target(name: "GameCore"),
        .testTarget(name: "GameCoreTests", dependencies: ["GameCore"]),
    ],
    swiftLanguageVersions: [.v5]
)

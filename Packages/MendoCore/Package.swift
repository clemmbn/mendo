// swift-tools-version: 6.0
// MendoCore: pure, unit-tested rules for the Mendo app (no interface code).
// Consumed by Mendo.xcodeproj as a local package. Test with:
//   swift test --package-path Packages/MendoCore
import PackageDescription

let package = Package(
    name: "MendoCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "MendoCore", targets: ["MendoCore"])
    ],
    targets: [
        .target(name: "MendoCore"),
        .testTarget(name: "MendoCoreTests", dependencies: ["MendoCore"]),
    ]
)

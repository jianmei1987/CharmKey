// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CharmKeyCore",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "CharmKeyCore",
            targets: ["CharmKeyCore"]
        )
    ],
    targets: [
        .target(
            name: "CharmKeyCore",
            path: "Sources/CharmKeyCore"
        ),
        .testTarget(
            name: "CharmKeyCoreTests",
            dependencies: ["CharmKeyCore"],
            path: "Tests/CharmKeyCoreTests"
        )
    ]
)

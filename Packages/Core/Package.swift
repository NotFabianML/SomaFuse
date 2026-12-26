// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SomaFuseCore",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "SomaFuseCore", targets: ["SomaFuseCore"])
    ],
    targets: [
        .target(name: "SomaFuseCore"),
        .testTarget(name: "SomaFuseCoreTests", dependencies: ["SomaFuseCore"])
    ]
)

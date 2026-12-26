// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SomaFuseWatchSync",
    platforms: [.iOS("26.0"), .watchOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "SomaFuseWatchSync", targets: ["SomaFuseWatchSync"])
    ],
    targets: [
        .target(name: "SomaFuseWatchSync"),
        .testTarget(name: "SomaFuseWatchSyncTests", dependencies: ["SomaFuseWatchSync"])
    ]
)

// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SomaFuseHealthContext",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "SomaFuseHealthContext", targets: ["SomaFuseHealthContext"])
    ],
    targets: [
        .target(name: "SomaFuseHealthContext"),
        .testTarget(name: "SomaFuseHealthContextTests", dependencies: ["SomaFuseHealthContext"])
    ]
)

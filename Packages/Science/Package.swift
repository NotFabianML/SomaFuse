// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SomaFuseScience",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "SomaFuseScience", targets: ["SomaFuseScience"])
    ],
    dependencies: [
        .package(name: "SomaFuseCore", path: "../Core")
    ],
    targets: [
        .target(
            name: "SomaFuseScience",
            dependencies: [.product(name: "SomaFuseCore", package: "SomaFuseCore")],
            path: "Registry/Sources"
        ),
        .testTarget(
            name: "SomaFuseScienceTests",
            dependencies: ["SomaFuseScience", .product(name: "SomaFuseCore", package: "SomaFuseCore")],
            path: "Registry/Tests"
        )
    ]
)

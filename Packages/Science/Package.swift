// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SomaFuseScience",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "SomaFuseScience", targets: ["SomaFuseScience"]),
        .library(name: "SomaFuseSpectra", targets: ["SomaFuseSpectra"]),
        .library(name: "SomaFuseTrends", targets: ["SomaFuseTrends"])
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
        ),
        .target(
            name: "SomaFuseSpectra",
            dependencies: [.product(name: "SomaFuseCore", package: "SomaFuseCore")],
            path: "Spectra/Sources"
        ),
        .testTarget(
            name: "SomaFuseSpectraTests",
            dependencies: ["SomaFuseSpectra"],
            path: "Spectra/Tests"
        ),
        .target(name: "SomaFuseTrends", path: "Trends/Sources"),
        .testTarget(
            name: "SomaFuseTrendsTests",
            dependencies: ["SomaFuseTrends", .product(name: "SomaFuseCore", package: "SomaFuseCore")],
            path: "Trends/Tests"
        )
    ]
)

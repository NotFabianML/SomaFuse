// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SomaFuseWeightExport",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "SomaFuseWeightExport", targets: ["SomaFuseWeightExport"])
    ],
    dependencies: [
        .package(path: "../../Core")
    ],
    targets: [
        .target(
            name: "SomaFuseWeightExport",
            dependencies: [.product(name: "SomaFuseCore", package: "Core")]
        ),
        .testTarget(
            name: "SomaFuseWeightExportTests",
            dependencies: ["SomaFuseWeightExport", .product(name: "SomaFuseCore", package: "Core")]
        )
    ]
)

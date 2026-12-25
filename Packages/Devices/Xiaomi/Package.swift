// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SomaFuseXiaomi",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "SomaFuseXiaomi", targets: ["SomaFuseXiaomi"])
    ],
    dependencies: [
        .package(path: "../../Core")
    ],
    targets: [
        .target(
            name: "SomaFuseXiaomi",
            dependencies: [.product(name: "SomaFuseCore", package: "Core")]
        ),
        .testTarget(
            name: "SomaFuseXiaomiTests",
            dependencies: ["SomaFuseXiaomi", .product(name: "SomaFuseCore", package: "Core")]
        )
    ]
)

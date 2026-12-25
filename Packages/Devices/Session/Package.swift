// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SomaFuseSession",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "SomaFuseSession", targets: ["SomaFuseSession"])
    ],
    dependencies: [
        .package(path: "../../Core"),
        .package(path: "../Xiaomi")
    ],
    targets: [
        .target(
            name: "SomaFuseSession",
            dependencies: [
                .product(name: "SomaFuseCore", package: "Core"),
                .product(name: "SomaFuseXiaomi", package: "Xiaomi")
            ]
        ),
        .testTarget(
            name: "SomaFuseSessionTests",
            dependencies: [
                "SomaFuseSession",
                .product(name: "SomaFuseCore", package: "Core"),
                .product(name: "SomaFuseXiaomi", package: "Xiaomi")
            ]
        )
    ]
)

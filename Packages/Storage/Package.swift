// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SomaFuseStorage",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "SomaFuseStorage", targets: ["SomaFuseStorage"])
    ],
    dependencies: [
        .package(path: "../Core"),
        .package(url: "https://github.com/groue/GRDB.swift.git", exact: "7.12.1")
    ],
    targets: [
        .target(
            name: "SomaFuseStorage",
            dependencies: [
                .product(name: "SomaFuseCore", package: "Core"),
                .product(name: "GRDB", package: "GRDB.swift")
            ]
        ),
        .testTarget(
            name: "SomaFuseStorageTests",
            dependencies: [
                "SomaFuseStorage",
                .product(name: "SomaFuseCore", package: "Core"),
                .product(name: "GRDB", package: "GRDB.swift")
            ]
        )
    ]
)

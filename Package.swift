// swift-tools-version: 5.7
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "AppAttestKit",
    platforms: [
        .iOS(.v14),
        .macOS(.v11)
    ],
    products: [
        .library(
            name: "AppAttestKit",
            targets: ["AppAttestKit"]),
    ],
    dependencies: [
        // No external dependencies
    ],
    targets: [
        .target(
            name: "AppAttestKit",
            dependencies: []),
        .testTarget(
            name: "AppAttestKitTests",
            dependencies: ["AppAttestKit"]),
    ]
)
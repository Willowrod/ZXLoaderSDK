// swift-tools-version: 5.10
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "ZXLoaderSDK",
    platforms: [
        .macOS(.v14),
        .iOS(.v17)
    ],
    products: [
        // Products define the executables and libraries a package produces, and make them visible to other packages.
        .library(
            name: "ZXLoaderSDK",
            targets: ["ZXLoaderSDK"]),
    ],
    dependencies: [
        // Shared machine types (Address, AddressSpace, SnapshotImage).
        .package(path: "../FAC_Common"),
    ],
    targets: [
        // Targets are the basic building blocks of a package. A target can define a module or a test suite.
        // Targets can depend on other targets in this package, and on products in packages this package depends on.
        .target(
            name: "ZXLoaderSDK",
            dependencies: ["FAC_Common"]),
        .testTarget(
            name: "ZXLoaderSDKTests",
            dependencies: ["ZXLoaderSDK"]),
    ]
)

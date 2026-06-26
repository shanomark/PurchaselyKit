// swift-tools-version: 5.8

import PackageDescription

let package = Package(
    name: "PurchaselyKit",
    platforms: [
        .iOS("15.6"),
        .macOS(.v12)
    ],
    products: [
        .library(
            name: "PurchaselyKit",
            targets: ["PurchaselyKit"]
        )
    ],
    targets: [
        .target(
            name: "PurchaselyKit"
        ),
        .testTarget(
            name: "PurchaselyKitTests",
            dependencies: ["PurchaselyKit"]
        )
    ],
    swiftLanguageVersions: [.v5]
)

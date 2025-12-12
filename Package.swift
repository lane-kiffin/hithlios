// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "debut",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(
            name: "debut",
            targets: ["debut"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/privy-io/privy-ios", from: "1.0.0"),
    ],
    targets: [
        .target(
            name: "debut",
            dependencies: [
                "PrivySDK"
            ]
        ),
        .testTarget(
            name: "debutTests",
            dependencies: ["debut"]
        ),
    ]
)

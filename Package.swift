// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "GetUpBPM",
    platforms: [
        .iOS(.v17),
        .watchOS(.v10),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "GetUpBPMShared",
            targets: ["GetUpBPMShared"]
        )
    ],
    targets: [
        .target(
            name: "GetUpBPMShared"
        ),
        .testTarget(
            name: "GetUpBPMSharedTests",
            dependencies: ["GetUpBPMShared"]
        )
    ]
)

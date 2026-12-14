// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TrenLink",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "TrenLinkCore",
            targets: ["TrenLinkCore"]
        ),
        .executable(
            name: "TrenLinkBeaconSim",
            targets: ["TrenLinkBeaconSim"]
        )
    ],
    targets: [
        .target(
            name: "TrenLinkCore",
            path: "Sources/TrenLinkCore"
        ),
        .executableTarget(
            name: "TrenLinkBeaconSim",
            dependencies: ["TrenLinkCore"],
            path: "Sources/TrenLinkBeaconSim"
        ),
        .testTarget(
            name: "TrenLinkCoreTests",
            dependencies: ["TrenLinkCore"],
            path: "Tests/TrenLinkCoreTests"
        )
    ]
)

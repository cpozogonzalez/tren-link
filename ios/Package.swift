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
        )
    ],
    targets: [
        .target(
            name: "TrenLinkCore",
            path: "Sources/TrenLinkCore",
            linkerSettings: [
                .linkedLibrary("z")
            ]
        ),
        .testTarget(
            name: "TrenLinkCoreTests",
            dependencies: ["TrenLinkCore"],
            path: "Tests/TrenLinkCoreTests"
        )
    ]
)

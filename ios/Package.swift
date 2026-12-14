// swift-tools-version: 5.9
import Foundation
import PackageDescription

let beaconSimInfoPlist = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .appendingPathComponent("Sources/TrenLinkBeaconSim/Info.plist")
    .path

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
            path: "Sources/TrenLinkCore",
            linkerSettings: [
                .linkedLibrary("z")
            ]
        ),
        .executableTarget(
            name: "TrenLinkBeaconSim",
            dependencies: ["TrenLinkCore"],
            path: "Sources/TrenLinkBeaconSim",
            exclude: ["Info.plist"],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", beaconSimInfoPlist
                ], .when(platforms: [.macOS]))
            ]
        ),
        .testTarget(
            name: "TrenLinkCoreTests",
            dependencies: ["TrenLinkCore"],
            path: "Tests/TrenLinkCoreTests"
        )
    ]
)

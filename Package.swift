// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "WiShot",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "WiShot", targets: ["WiShot"]),
        .library(name: "WiShotCore", targets: ["WiShotCore"]),
    ],
    targets: [
        .target(name: "WiShotCore"),
        .executableTarget(
            name: "WiShot",
            dependencies: ["WiShotCore"],
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
        .testTarget(name: "WiShotCoreTests", dependencies: ["WiShotCore"]),
        .testTarget(name: "WiShotAppTests", dependencies: ["WiShot"]),
    ]
)

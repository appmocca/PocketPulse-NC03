// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PocketPulse",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "PocketPulse", targets: ["PocketPulse"])
    ],
    targets: [
        .target(
            name: "PocketPulseKit",
            path: "Sources/PocketPulse"
        ),
        .executableTarget(
            name: "PocketPulse",
            dependencies: ["PocketPulseKit"],
            path: "Sources/PocketPulseMain"
        ),
        .testTarget(
            name: "PocketPulseTests",
            dependencies: ["PocketPulseKit"],
            path: "Tests/PocketPulseTests"
        )
    ]
)

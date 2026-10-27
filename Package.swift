// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Twofold",
    platforms: [.macOS("26.0")],
    targets: [
        .target(name: "TwofoldCore"),
        .executableTarget(
            name: "Twofold",
            dependencies: ["TwofoldCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "SelfTest",
            dependencies: ["TwofoldCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)

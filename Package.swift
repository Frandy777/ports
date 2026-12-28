// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "Ports",
    platforms: [.macOS(.v27)],
    targets: [
        .executableTarget(
            name: "Ports",
            path: "Sources/Ports",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)

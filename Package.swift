// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Jeonsa",
    platforms: [.macOS("26.0")],
    targets: [
        .executableTarget(
            name: "Jeonsa",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)

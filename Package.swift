// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SymconVisuDuo",
    platforms: [.macOS(.v15)],
    targets: [
        // Adressen, Layout und Symcon-API ohne Oberfläche, damit alles testbar bleibt.
        .target(name: "VisuKit"),
        .executableTarget(
            name: "SymconVisuDuo",
            dependencies: ["VisuKit"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(name: "VisuKitTests", dependencies: ["VisuKit"]),
    ]
)

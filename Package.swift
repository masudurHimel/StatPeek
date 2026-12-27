// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "StatPeek",
    platforms: [.macOS(.v14)],
    targets: [
        // What the app and its update helper share. No networking.
        .target(
            name: "UpdateProtocol",
            path: "Sources/UpdateProtocol",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        // The app. Sandboxed, with no network permission.
        .executableTarget(
            name: "StatPeek",
            dependencies: ["UpdateProtocol"],
            path: "Sources/StatPeek",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        // The update helper. The only code that can go online.
        .executableTarget(
            name: "StatPeekUpdater",
            dependencies: ["UpdateProtocol"],
            path: "Sources/StatPeekUpdater",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "StatPeekTests",
            dependencies: ["StatPeek", "UpdateProtocol"],
            path: "Tests/StatPeekTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)

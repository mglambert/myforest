// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MyForest",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "MyForest", targets: ["MyForest"])
    ],
    targets: [
        .executableTarget(
            name: "MyForest",
            path: "Sources/MyForest"
        ),
        .testTarget(
            name: "MyForestTests",
            dependencies: ["MyForest"],
            path: "Tests/MyForestTests"
        )
    ],
    swiftLanguageVersions: [.v5]
)

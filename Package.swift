// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MacTime",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "MacTime",
            path: "Sources/MacTime"
        )
    ]
)

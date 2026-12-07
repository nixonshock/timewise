// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Timewise",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "Timewise",
            path: "Sources/Timewise"
        )
    ]
)

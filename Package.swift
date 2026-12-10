// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DailyHadith",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "DailyHadith", path: "Sources/DailyHadith")
    ]
)

// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Back2Back",
    platforms: [.macOS(.v14)],
    targets: [
        // Pure logic with no calendar, UI or network access. Easy to read and test.
        .target(name: "Back2BackCore"),
        .executableTarget(name: "Back2Back", dependencies: ["Back2BackCore"]),
        .executableTarget(name: "Back2BackChecks", dependencies: ["Back2BackCore"], path: "Tests/Back2BackChecks"),
    ]
)

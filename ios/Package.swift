// swift-tools-version:5.9
// Lets CI (and Linux) run the core unit tests with `swift test`.
// The iOS app itself is built by XcodeGen + xcodebuild, which compiles Shared/Core straight into the app.
import PackageDescription

let package = Package(
    name: "SweepCleanCore",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [.library(name: "SweepCleanCore", targets: ["SweepCleanCore"])],
    targets: [
        .target(name: "SweepCleanCore", path: "Shared/Core"),
        .testTarget(name: "SweepCleanCoreTests", dependencies: ["SweepCleanCore"], path: "Tests/SweepCleanCoreTests"),
    ]
)

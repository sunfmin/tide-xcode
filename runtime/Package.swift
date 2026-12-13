// swift-tools-version: 6.0
// The native scene runtime (docs/adr/0007-native-host.md): the scenario
// library an app's screens declare their scenarios with, and the hosts that
// run them, one session per client, without a simulator: the macOS host,
// and the iOS host's app, which runs on a Mac with Apple silicon.
import PackageDescription

let package = Package(
    name: "TideRuntime",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "TideScene", targets: ["TideScene"]),
        .executable(name: "tide-host", targets: ["tide-host"]),
    ],
    targets: [
        .target(name: "TideScene"),
        .target(name: "TideConformance", dependencies: ["TideScene"]),
        .target(name: "TideHost", dependencies: ["TideScene", "TideConformance"]),
        .executableTarget(name: "tide-host", dependencies: ["TideHost"]),
        // The iOS host's app: built for iOS by `IOSHost`, never run on macOS.
        .executableTarget(name: "tide-ios-host", dependencies: ["TideHost"]),
        .testTarget(name: "TideSceneTests", dependencies: ["TideScene"]),
        .testTarget(name: "TideHostTests", dependencies: ["TideHost"]),
    ],
    swiftLanguageModes: [.v5]
)

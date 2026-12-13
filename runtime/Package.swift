// swift-tools-version: 6.0
// The native scene runtime (docs/adr/0007-native-host.md): the scenario
// library an app's screens declare their scenarios with, and the hosts that
// run them, one session per client, without a simulator: the macOS host,
// and the iOS host's app, which runs on a Mac with Apple silicon.
//
// tide-xcode carries Package.swift and Sources and builds the hosts from
// them in its cache (docs/adr/0019-host-in-tide-xcode.md): there the tests
// are absent, and so are their targets.
import Foundation
import PackageDescription

let tests: [Target] = FileManager.default.fileExists(atPath: Context.packageDirectory + "/Tests") ? [
    .testTarget(name: "TideSceneTests", dependencies: ["TideScene"]),
    .testTarget(name: "TideHostTests", dependencies: ["TideHost"]),
    // truefit's simulation of the iOS host's app lifecycle (runtime/sim.sh).
    .executableTarget(name: "tide-host-sim", dependencies: ["TideHost"], path: "Tests/TideHostSim"),
] : []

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
    ] + tests,
    swiftLanguageModes: [.v5]
)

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

/// The oldest macOS the runtime runs on.
let macOS = "14.0"

/// The macOS host is linked recording the SDK this build compiles against,
/// the one `SDKROOT` names, as an app Xcode builds is: SwiftUI lays out a
/// window as that SDK's apps get it. SwiftPM's link records the deployment
/// target as the SDK, and SwiftUI then draws the host's windows as a macOS
/// 14 app's: a toolbar without its flexible spaces, a `.primaryAction`
/// mid-bar.
let builtWith: [LinkerSetting] = Context.environment["SDKROOT"]
    .flatMap { try? Data(contentsOf: URL(fileURLWithPath: $0).appendingPathComponent("SDKSettings.json")) }
    .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
    .flatMap { $0["Version"] as? String }
    .map { sdk in
        [.unsafeFlags(["-Xlinker", "-platform_version", "-Xlinker", "macos", "-Xlinker", macOS, "-Xlinker", sdk], .when(platforms: [.macOS]))]
    } ?? []

let package = Package(
    name: "TideRuntime",
    platforms: [.macOS(macOS), .iOS(.v17)],
    products: [
        .library(name: "TideScene", targets: ["TideScene"]),
        .executable(name: "tide-host", targets: ["tide-host"]),
    ],
    targets: [
        .target(name: "TideScene"),
        .target(name: "TideConformance", dependencies: ["TideScene"]),
        .target(name: "TideHost", dependencies: ["TideScene", "TideConformance"]),
        .executableTarget(name: "tide-host", dependencies: ["TideHost"], linkerSettings: builtWith),
        // The iOS host's app: built for iOS by `IOSHost`, never run on macOS.
        .executableTarget(name: "tide-ios-host", dependencies: ["TideHost"]),
    ] + tests,
    swiftLanguageModes: [.v5]
)

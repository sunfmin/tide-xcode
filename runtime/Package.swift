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

/// The version of the macOS SDK this build compiles against, as `xcrun`
/// names it; nil where it cannot tell.
func sdkVersion() -> String? {
    let xcrun = Process()
    xcrun.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
    xcrun.arguments = ["--sdk", "macosx", "--show-sdk-version"]
    let out = Pipe()
    xcrun.standardOutput = out
    xcrun.standardError = FileHandle.nullDevice
    guard (try? xcrun.run()) != nil else { return nil }
    let said = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    xcrun.waitUntilExit()
    let version = said.trimmingCharacters(in: .whitespacesAndNewlines)
    return xcrun.terminationStatus == 0 && !version.isEmpty ? version : nil
}

/// The macOS host links the SDK it is built with, as an app Xcode builds
/// does: `swift build` records the deployment target as the SDK, and AppKit
/// draws an executable linked before macOS 26 in the design before Liquid
/// Glass, a prominent toolbar button plain (`vtool -show-build` of the
/// host `swift build` 6.4.2 made printed `sdk 14.0` on the 27.2 SDK).
let linksItsSDK: [LinkerSetting] = sdkVersion().map { sdk in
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
        .executableTarget(name: "tide-host", dependencies: ["TideHost"], linkerSettings: linksItsSDK),
        // The iOS host's app: built for iOS by `IOSHost`, never run on macOS.
        .executableTarget(name: "tide-ios-host", dependencies: ["TideHost"]),
    ] + tests,
    swiftLanguageModes: [.v5]
)

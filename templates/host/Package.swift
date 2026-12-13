// swift-tools-version: 6.0
// Written by tide-xcode into a project's .build/tide/host to draw its store
// screenshots: the native host of runtime/ (docs/adr/0007-native-host.md),
// without its tests and reference prototype. It loads the project's scenes
// library as `tide-host` loads any.
import PackageDescription

let package = Package(
    name: "TideHost",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "tide-host", targets: ["tide-host"]),
    ],
    targets: [
        .target(name: "TideScene"),
        .target(name: "TideConformance", dependencies: ["TideScene"]),
        .target(name: "TideHost", dependencies: ["TideScene", "TideConformance"]),
        .executableTarget(name: "tide-host", dependencies: ["TideHost"]),
    ],
    swiftLanguageModes: [.v5]
)

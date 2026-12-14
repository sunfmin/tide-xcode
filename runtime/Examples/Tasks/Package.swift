// swift-tools-version: 6.0
// The reference prototype: production SwiftUI screens of a task list,
// their scenarios, and the dynamic library the macOS host loads them from.
import PackageDescription

let package = Package(
    name: "Tasks",
    defaultLocalization: "en",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "TasksApp", targets: ["TasksApp"]),
        .library(name: "TasksScenes", type: .dynamic, targets: ["TasksScenes"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .target(name: "TasksApp", dependencies: [.product(name: "TideScene", package: "runtime")], resources: [.process("Localizable.xcstrings")]),
        .target(name: "TasksScenes", dependencies: ["TasksApp"]),
        .testTarget(name: "TasksAppTests", dependencies: ["TasksApp"]),
    ],
    swiftLanguageModes: [.v5]
)

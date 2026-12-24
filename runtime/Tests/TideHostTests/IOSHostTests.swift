import AppKit
import CryptoKit
import Foundation
import TideScene
import XCTest

@testable import TideHost

/// What the iOS host is before it runs: refused without the host's signing
/// credentials, with nothing in its place; a profile picked only when it
/// lets the identity run the app on this Mac; an iOS app, built for iOS.
@MainActor
final class IOSHostSetupTests: XCTestCase {
    func testWithoutSigningCredentialsTheIOSHostStopsWithTheFixAndNothingStandsIn() {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("tide-ios-refused-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: scratch) }
        let before = Command.ran.count
        XCTAssertThrowsError(try IOSHost(package: HostTests.package, product: "TasksScenes", scratch: scratch, environment: [:])) { error in
            let said = "\(error)"
            XCTAssertTrue(said.contains("APPLE_DEV_P12_B64, APPLE_DEV_P12_PASSWORD, APPLE_DEV_TEAM are not set"), said)
            XCTAssertTrue(said.contains("rolesmith env apple-dev-signing"), said)
            XCTAssertTrue(said.contains("No other host stands in for iOS"), said)
        }
        XCTAssertThrowsError(try IOSHost.prepare(package: HostTests.package, product: "TasksScenes", scratch: scratch, environment: [:]), "a build ahead is refused as the host is") { error in
            XCTAssertTrue("\(error)".contains("rolesmith env apple-dev-signing"), "\(error)")
        }
        XCTAssertEqual(Array(Command.ran.dropFirst(before)), [], "nothing built, signed or launched")
    }

    func testTheBuildSecondsAreTheLibrarysPlusTheApps() throws {
        let library = URL(fileURLWithPath: "/b/libTasksScenes.dylib")
        let executable = URL(fileURLWithPath: "/b/tide-ios-host")
        let built = try IOSHost.build(library: { (library, 2.5) }, app: { (executable, 4.0) })
        XCTAssertEqual(built.library, library)
        XCTAssertEqual(built.executable, executable)
        XCTAssertEqual(built.seconds, 6.5)
    }

    /// Every run of one runtime builds the app in one scratch path: one
    /// that finds another building there waits for it, then builds.
    func testTheAppIsBuiltByOneRunAtATimeTheOtherWaiting() throws {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("tide-ios-app-\(UUID().uuidString)/.build/ios-simulator").path
        defer { try? FileManager.default.removeItem(atPath: URL(fileURLWithPath: scratch).deletingLastPathComponent().deletingLastPathComponent().path) }
        try FileManager.default.createDirectory(atPath: URL(fileURLWithPath: scratch).deletingLastPathComponent().path, withIntermediateDirectories: true)
        let other = open(scratch + ".lock", O_CREAT | O_RDWR, 0o600)
        XCTAssertGreaterThanOrEqual(other, 0)
        XCTAssertEqual(flock(other, LOCK_EX), 0)
        nonisolated(unsafe) var built = false
        let done = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            built = (try? AppBuild.exclusively(scratch, of: "P") { true }) ?? false
            done.signal()
        }
        XCTAssertEqual(done.wait(timeout: .now() + 0.5), .timedOut, "built while another run built there")
        close(other)
        XCTAssertEqual(done.wait(timeout: .now() + 10), .success)
        XCTAssertTrue(built)
        XCTAssertEqual(try AppBuild.exclusively(scratch, of: "P") { 7 }, 7, "the lock is let go after each build")
    }

    func testAProfileLetsTheIdentityRunTheAppOnlyUnexpiredForItsTeamOnAMacItLists() {
        // The plist a profile decodes to, with one certificate.
        let certificate = Data("the identity's certificate".utf8)
        let sha1 = Insecure.SHA1.hash(data: certificate).map { String(format: "%02X", $0) }.joined()
        let profile = Profile([
            "Name": "team", "TeamIdentifier": ["T1"], "ExpirationDate": Date(timeIntervalSince1970: 2_000_000_000),
            "Platform": ["iOS", "xrOS"], "ProvisionedDevices": ["MAC-1"], "DeveloperCertificates": [certificate],
            "Entitlements": ["application-identifier": "T1.*", "get-task-allow": true],
        ], path: URL(fileURLWithPath: "/p.mobileprovision"))
        XCTAssertTrue(profile.getTaskAllow)
        let now = Date(timeIntervalSince1970: 1_900_000_000)
        func refusal(team: String = "T1", bundle: String = "dev.tidexcode.host", certificate: String? = nil, device: String = "MAC-1", at: Date? = nil) -> String? {
            profile.refusal(team: team, bundleID: bundle, certificate: certificate ?? sha1.lowercased(), device: device, now: at ?? now)
        }
        XCTAssertNil(refusal(), "a wildcard of the team, this Mac listed, the certificate admitted")
        XCTAssertEqual(refusal(team: "T2"), "of team T1")
        XCTAssertEqual(refusal(device: "MAC-2"), "without this Mac")
        XCTAssertEqual(refusal(certificate: "CD34"), "without the certificate")
        XCTAssertEqual(refusal(at: Date(timeIntervalSince1970: 2_100_000_000)), "expired")
        var exact = profile
        exact.applicationIdentifier = "T1.com.other.app"
        XCTAssertEqual(exact.refusal(team: "T1", bundleID: "dev.tidexcode.host", certificate: sha1, device: "MAC-1", now: now), "for T1.com.other.app")
        var mac = profile
        mac.platforms = ["OSX"]
        XCTAssertEqual(mac.refusal(team: "T1", bundleID: "dev.tidexcode.host", certificate: sha1, device: "MAC-1", now: now), "not for iOS")
    }

    /// Of the profiles that let it run: the app's own before a wildcard,
    /// however long that lasts, then the one that expires last. With none,
    /// the refusal names why each is not it.
    func testTheAppsOwnProfileIsPickedBeforeAWildcardThenTheOneThatExpiresLast() throws {
        let certificate = Data("the identity's certificate".utf8)
        let sha1 = Insecure.SHA1.hash(data: certificate).map { String(format: "%02X", $0) }.joined()
        func profile(_ name: String, _ bundle: String, days: Double, device: String = "MAC-1") -> Profile {
            Profile([
                "Name": name, "TeamIdentifier": ["T1"], "ExpirationDate": Date().addingTimeInterval(days * 86400),
                "Platform": ["iOS"], "ProvisionedDevices": [device], "DeveloperCertificates": [certificate],
                "Entitlements": ["application-identifier": "T1.\(bundle)"],
            ], path: URL(fileURLWithPath: "/\(name).mobileprovision"))
        }
        func pick(_ profiles: [Profile]) throws -> String {
            try Profile.pick(profiles, team: "T1", bundleID: "dev.app", certificate: sha1, device: "MAC-1", in: [URL(fileURLWithPath: "/profiles")]).name
        }
        let (wildcard, longer) = (profile("wildcard", "*", days: 300), profile("longer", "*", days: 350))
        let (own, later) = (profile("own", "dev.app", days: 10), profile("later", "dev.app", days: 20))
        let elsewhere = profile("elsewhere", "dev.app", days: 400, device: "MAC-2")
        XCTAssertEqual(try pick([longer, wildcard]), "longer")
        XCTAssertEqual(try pick([longer, later, own, elsewhere]), "later")
        XCTAssertThrowsError(try pick([elsewhere, profile("old", "*", days: -1)])) { error in
            XCTAssertTrue("\(error)".contains("in /profiles: elsewhere: without this Mac; old: expired."), "\(error)")
        }
        XCTAssertThrowsError(try pick([])) { XCTAssertTrue("\($0)".contains("there are none"), "\($0)") }
    }

    func testTheAppIsAnIOSAppForIPhoneAndIPadNamingItsLibraryAndRevision() {
        let info = IOSHost.info(executable: "tide-ios-host", bundleID: "dev.tidexcode.host.2", library: "libTasksScenes.dylib", revision: "abc123")
        XCTAssertEqual(info["CFBundleIdentifier"] as? String, "dev.tidexcode.host.2")
        XCTAssertEqual(info["CFBundleSupportedPlatforms"] as? [String], ["iPhoneOS"])
        XCTAssertEqual(info["UIDeviceFamily"] as? [Int], [1, 2])
        XCTAssertEqual(info["LSRequiresIPhoneOS"] as? Bool, true)
        XCTAssertEqual(info["CFBundleExecutable"] as? String, "tide-ios-host")
        XCTAssertEqual(info["TideLibrary"] as? String, "libTasksScenes.dylib")
        XCTAssertEqual(info["TideRevision"] as? String, "abc123")
        XCTAssertNotNil(info["UIApplicationSceneManifest"], "one scene: what UIKit's scene life cycle asks")
    }

    func testADeviceIsNamedByItsUDIDAndReachedOverSSHWhenPairedElsewhere() throws {
        XCTAssertEqual(try Device("00008150-0001"), Device(udid: "00008150-0001"))
        XCTAssertEqual(try Device("00008150-0001@studio"), Device(udid: "00008150-0001", via: "studio"))
        for bad in ["", "@studio", "00008150-0001@"] { XCTAssertThrowsError(try Device(bad), bad) }
        XCTAssertEqual(Device(udid: "U").devicectl(["install", "app", "/a b/T.app"]),
                       ["xcrun", "devicectl", "device", "install", "app", "--device", "U", "/a b/T.app"])
        // SSH hands the remote shell one line: every word arrives as it was.
        XCTAssertEqual(Device(udid: "U", via: "h").command(["printf", "it's a b"]),
                       ["ssh", "-o", "BatchMode=yes", "h", "--", "'printf'", "'it'\\''s a b'"])
    }

    /// An app that writes nothing in time is named by where its main
    /// thread is: the heaviest path of `sample`'s call graph, innermost
    /// first.
    func testASilentAppIsNamedByWhereItsMainThreadIs() {
        let sampled = """
        Call graph:
            1000 Thread_1   DispatchQueue_1: com.apple.main-thread  (serial)
            + 1000 start  (in dyld) + 6652  [0x1]
            +   1000 main  (in tide-ios-host) + 136  [0x2]  main.swift:94
            +     999 static Canvas.enableAccessibility()  (in tide-ios-host) + 356  [0x3]
            +     ! 999 _AXSApplicationAccessibilitySetEnabled  (in libAccessibility.dylib) + 240  [0x4]
            +     1 other  (in tide-ios-host) + 1  [0x5]
            1000 Thread_2
            + 1000 elsewhere  (in libsystem_kernel.dylib) + 8  [0x6]
        """
        XCTAssertEqual(Launched.stuck(sampled), "Its main thread was in: _AXSApplicationAccessibilitySetEnabled (libAccessibility.dylib) < static Canvas.enableAccessibility() (tide-ios-host) < main (tide-ios-host) < start (dyld)")
    }

    /// An app SIGKILLed while starting up counts to AppKit as one that
    /// crashed reopening its windows: its next launch waits on an alert
    /// asking whether to reopen them, idle in its run loop, and no scene
    /// connects (the trial of 2026-12-14). The app is launched asking nothing of an
    /// earlier run's windows; one held at an alert is named, with the way
    /// out, not by the run loop's innermost frames.
    func testTheAppIsLaunchedIgnoringAnEarlierRunsWindowsAndAnAlertThatHoldsItIsNamed() {
        let directory = URL(fileURLWithPath: "/s/app-0")
        XCTAssertEqual(Launched.open(URL(fileURLWithPath: "/s/app-0/TideHost.app"), in: directory),
                       ["open", "-n", "--stdin", "/s/app-0/stdin", "--stdout", "/s/app-0/stdout", "--stderr", "/s/app-0/stderr.log",
                        "/s/app-0/TideHost.app", "--args", "-ApplePersistenceIgnoreState", "YES"])
        let sampled = """
        Call graph:
            991 Thread_1   DispatchQueue_1: com.apple.main-thread  (serial)
            + 991 start  (in dyld) + 6652  [0x1]
            +   991 main  (in tide-ios-host) + 392  [0x2]  main.swift:104
            +     991 UIApplicationMain  (in UIKitCore) + 148  [0x3]
            +       991 -[NSApplication(NSAppleEventHandling) _handleAEOpenEvent:]  (in AppKit) + 480  [0x4]
            +         991 -[NSPersistentUIManager promptToIgnorePersistentState]  (in AppKit) + 60  [0x5]
            +           991 -[NSPersistentUIRestorer promptToIgnorePersistentStateWithCrashHistory:]  (in AppKit) + 240  [0x6]
            +             991 -[NSAlert runModal]  (in AppKit) + 196  [0x7]
            +               991 _NSTryRunModal  (in AppKit) + 100  [0x8]
            +                 991 __CFRunLoopRun  (in CoreFoundation) + 1188  [0x9]
            +                   991 __CFRunLoopServiceMachPort  (in CoreFoundation) + 160  [0xa]
            +                     991 mach_msg2_trap  (in libsystem_kernel.dylib) + 8  [0xb]
        """
        let said = Launched.stuck(sampled) ?? ""
        XCTAssertTrue(said.contains("an alert asking whether to reopen the windows of a launch that ended unexpectedly"), said)
        XCTAssertTrue(said.contains("upgrade tide-xcode"), said)
        XCTAssertFalse(said.contains("mach_msg2_trap"), said)
        let other = sampled.replacingOccurrences(of: "promptToIgnorePersistentState", with: "showSomething")
        XCTAssertEqual(Launched.stuck(other), "Its main thread waits on a modal alert, which no one answers, so no scene connects: -[NSPersistentUIRestorer showSomethingWithCrashHistory:] (AppKit) < -[NSPersistentUIManager showSomething] (AppKit) < -[NSApplication(NSAppleEventHandling) _handleAEOpenEvent:] (AppKit)")
    }

    func testADevicesCommandIsALineNumberedInTheOrderSent() {
        XCTAssertEqual(CommandLoop.inboxLine(3, #"{"command":"catalog"}"#), "3\t{\"command\":\"catalog\"}\n")
        XCTAssertEqual(CommandLoop.inboxPath, "Documents/command")
    }

    /// What a signing needs before it signs, its keychain, is made while
    /// the build runs, not after it: two halves of 300 ms take one; when
    /// the build fails, what was made is discarded, and when the keychain
    /// fails, the build still ends first.
    func testTheKeychainIsMadeBesideTheBuildAndDiscardedWhenTheBuildFails() throws {
        let start = Monotonic.now()
        let both = try Beside.run({ usleep(300_000); return "keychain" }, discard: { _ in XCTFail("kept") }) { () -> String in
            usleep(300_000)
            return "built"
        }
        XCTAssertEqual([both.side, both.main], ["keychain", "built"])
        XCTAssertLessThan(Monotonic.since(start), 550, "at once, not one after the other")

        var discarded: [String] = []
        XCTAssertThrowsError(try Beside.run({ usleep(50_000); return "keychain" }, discard: { discarded.append($0) }) { () -> String in
            throw HostError.build("red")
        }) { XCTAssertEqual("\($0)", "\(HostError.build("red"))", "the build's failure, not the keychain's") }
        XCTAssertEqual(discarded, ["keychain"], "made, then deleted")

        var built = false
        XCTAssertThrowsError(try Beside.run({ () -> String in throw HostError.refused("no keychain") }, discard: { _ in }) { built = true })
        XCTAssertTrue(built)
    }

    func testTheIOSBuildIsKeptApartFromTheMacs() {
        let package = URL(fileURLWithPath: "/p/Tasks")
        XCTAssertEqual(IOSHost.iOSScratch(["-Xswiftc", "-DFREE"], package), ["-Xswiftc", "-DFREE", "--scratch-path", "/p/Tasks/.build/ios"])
        XCTAssertEqual(IOSHost.iOSScratch(["--scratch-path", "/s"], package), ["--scratch-path", "/s-ios"])
    }

    /// The iOS host's app and the prototype's library compile for iOS and
    /// are iOS binaries: an unsigned build, which no run counts as native.
    /// The host's code in the app is optimised, the prototype's is not
    /// (ADR 0052).
    func testTheAppAndTheLibraryAreBuiltForIOS() throws {
        let (library, app) = try IOSHost.builders(HostTests.package, "TasksScenes", [], forSimulator: false)
        let executable = try app.executable().0
        // The library's first build starts from a copy of the app's, for the
        // same SDK: the system's modules are not built a second time.
        if !FileManager.default.fileExists(atPath: library.scratch) {
            try MacHostTests.clone(URL(fileURLWithPath: app.builder.scratch), to: URL(fileURLWithPath: library.scratch))
        }
        let scenes = try library.build().library
        for built in [executable, scenes] {
            XCTAssertEqual(try IOSHostSetupTests.linked(built).platform, "IOS", built.lastPathComponent)
        }
        XCTAssertTrue(try IOSHostSetupTests.optimised(executable), "the host's code is unoptimised")
        XCTAssertFalse(try IOSHostSetupTests.optimised(scenes), "the prototype's code is optimised")
        try IOSHostSetupTests.assertRecordsItsSDK(executable, "iphoneos")
    }

    /// Whether the Swift code of `binary` was built with `-O`: the compiler
    /// specialises generic functions (`Tg5`) then alone.
    static func optimised(_ binary: URL) throws -> Bool {
        try Command.run(["xcrun", "nm", binary.path], forSimulator: true).output.split(separator: "\n").contains { $0.hasSuffix("Tg5") }
    }

    /// `executable` is linked recording the version of `sdk`, as Xcode links
    /// an app: iOS picks the design it draws one in by it (ADR 0036).
    static func assertRecordsItsSDK(_ executable: URL, _ sdk: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let version = try Command.run(["xcrun", "--sdk", sdk, "--show-sdk-version"], forSimulator: true).output.trimmingCharacters(in: .whitespacesAndNewlines)
        let linked = try linked(executable)
        XCTAssertEqual([linked.sdk, linked.minos], [version, "17.0"], file: file, line: line)
    }

    /// What `vtool` reads of how `binary` was linked.
    private static func linked(_ binary: URL) throws -> (platform: String?, minos: String?, sdk: String?) {
        let words = try Command.run(["xcrun", "vtool", "-show-build", binary.path], forSimulator: true).output.split(whereSeparator: \.isWhitespace).map(String.init)
        func after(_ name: String) -> String? { words.lastIndex(of: name).flatMap { $0 + 1 < words.count ? words[$0 + 1] : nil } }
        return (after("platform"), after("minos"), after("sdk"))
    }

    /// The app's input is read from its start, each line held until it is
    /// answered, and its end is said at once, nothing waiting on it.
    func testTheAppsInputIsHeldFromItsStartAndItsEndIsSaidAtOnce() throws {
        let pipe = Pipe()
        let ended = expectation(description: "ended")
        let input = Lines(pipe.fileHandleForReading) { ended.fulfill() }
        pipe.fileHandleForWriting.write(Data("one\ntwo\n".utf8))
        try pipe.fileHandleForWriting.close()
        wait(for: [ended], timeout: 5)
        XCTAssertEqual([input.next(), input.next(), input.next()], ["one", "two", nil], "held though no one took them before the end")
    }
}

/// The iOS host running: the app signed for development and launched on
/// this Mac as an iOS app, iOS's UIKit and SwiftUI drawing the reference
/// prototype's production views. It needs the host's signing credentials
/// (`rolesmith env apple-dev-signing -- swift test`) and a Mac with Apple
/// silicon this team's profile lists; without them each test is skipped,
/// saying so, and no other host stands in.
@MainActor
final class IOSHostTests: XCTestCase {
    static var shared: IOSHost?
    static var tasks: URL?
    /// The name its app runs under, no run's before: macOS writes 25 crash
    /// reports of one process name and then none.
    static let named = "tide-ios-host.\(UUID().uuidString.prefix(6).lowercased())"
    static let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("tide-ios-host-tests-\(UUID().uuidString)")
    var out: URL!

    var host: IOSHost { IOSHostTests.shared! }

    override func setUp() async throws {
        if IOSHostTests.shared == nil {
            let environment = ProcessInfo.processInfo.environment
            guard DevelopmentSigning.variables.allSatisfy({ !(environment[$0] ?? "").isEmpty }) else {
                throw XCTSkip("the iOS host runs only signed for development: run with `rolesmith env apple-dev-signing -- swift test`")
            }
            let copy = try IOSHostTests.copyOfTasks()
            IOSHostTests.tasks = copy
            // TIDE_IOS_DEVICE=<udid>[@<ssh host>] runs them on that device.
            let device = try environment["TIDE_IOS_DEVICE"].map(Device.init)
            IOSHostTests.shared = try IOSHost(package: copy, product: "TasksScenes", scratch: IOSHostTests.scratch.appendingPathComponent("host"), device: device, named: IOSHostTests.named)
        }
        out = FileManager.default.temporaryDirectory.appendingPathComponent("tide-ios-test-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        for id in ["a", "b", "x"] { _ = IOSHostTests.shared?.handle(HostCommand(.close, session: id)) }
        if let out { try? FileManager.default.removeItem(at: out) }
    }

    override class func tearDown() {
        MainActor.assumeIsolated {
            shared?.close()
            shared = nil
            CrashReport.remove(of: named)
        }
        try? FileManager.default.removeItem(at: scratch)
    }

    /// `package`, copied where an edit cannot reach the repository, what its
    /// links name (the starter's TideScene) copied in their place.
    static func copy(of package: URL) throws -> URL {
        let copy = scratch.appendingPathComponent(package.lastPathComponent)
        try? FileManager.default.removeItem(at: copy)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        let synced = try Command.run(["rsync", "-a", "--copy-links", "--exclude", ".build", "--exclude", ".swiftpm", package.path + "/", copy.path + "/"])
        XCTAssertEqual(synced.status, 0, synced.output)
        return copy
    }

    /// The starter with every word of its own and its sample's in Urdu and
    /// Pakistan's Punjabi a Nastaliq one with a tall stroke and one with a deep tail.
    static func copyInNastaliq() throws -> URL { try copy(saying: ["ur": "گیا کام", "pa-Aran": "گیا کام"]) }

    /// The starter with every word of its own and its sample's in each
    /// language of `words` that language's.
    static func copy(saying words: [String: String]) throws -> URL {
        let copy = try Self.copy(of: IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app"))
        for name in ["Localizable", "Sample"] {
            let catalog = copy.appendingPathComponent("Sources/TideStarterApp/\(name).xcstrings")
            var table = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: catalog)) as? [String: Any])
            table["strings"] = try XCTUnwrap(table["strings"] as? [String: Any]).mapValues { _ in
                ["localizations": words.mapValues { ["stringUnit": ["state": "translated", "value": $0]] }]
            }
            try JSONSerialization.data(withJSONObject: table).write(to: catalog)
        }
        return copy
    }

    /// The elements of `capture` with words whose ink crosses the top or the
    /// foot of their own box: a dark pixel in the row next to it. Not the
    /// heading of a state with nothing to show, taller than wide, whose frame
    /// is its symbol's and its letters' without the line's room:
    /// `TypesettingTests` holds its style.
    static func crossed(_ capture: Capture) throws -> [String] {
        let pixels = try Pixels(capture.path)
        return capture.elements.filter { ($0.text ?? $0.label)?.contains("گیا") == true && $0.frame[3] < $0.frame[2] }.flatMap { element in
            let (x, y, width, height) = (element.frame[0], element.frame[1], element.frame[2], element.frame[3])
            return [("top", y - 0.5), ("foot", y + height)].filter { edge in
                pixels.within(x: x, y: edge.1, width: width, height: 0.5).contains { max($0.red, $0.green, $0.blue) < 0.5 }
            }.map { "\(capture.path) \(element.id) \($0.0) \(element.frame)" }
        }
    }

    /// How wide the dark ink in `frame` is, and how tall in its last point
    /// on the right, in points: a stroke's tip, or the flat of one cut.
    static func ink(_ pixels: Pixels, _ frame: [Double]) -> (width: Double, tip: Double)? {
        func inked(_ x: Double, _ y: Double, _ height: Double) -> Bool {
            pixels.within(x: x, y: y, width: 1, height: height).contains { max($0.red, $0.green, $0.blue) < 0.4 }
        }
        let columns = stride(from: frame[0].rounded(.down), to: frame[0] + frame[2], by: 1).filter { inked($0, frame[1], frame[3]) }
        guard let first = columns.first, let last = columns.last else { return nil }
        return (last - first, 0.5 * Double(stride(from: frame[1], to: frame[1] + frame[3], by: 0.5).filter { inked(last, $0, 0.5) }.count))
    }

    /// The starter with the opened item in an inspector, as in `help design`'s wide layout.
    static func copyWithDetailInspector() throws -> URL {
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try Self.copy(of: starter)
        let screens = copy.appendingPathComponent("Sources/TideStarterApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let root = try XCTUnwrap(text.range(of: "\n        root\n"))
        try text.replacingCharacters(in: root, with: """

                NavigationStack { Color.white }
                    .inspector(isPresented: .constant(true)) {
                        NavigationStack { pane }
                            .inspectorColumnWidth(380)
                    }

        """).write(to: screens, atomically: true, encoding: .utf8)
        return copy
    }

    /// The code `tide-xcode help screens` gives, read from the help itself:
    /// from the line `first`, the only one, to the end of its block.
    static func helpsCode(from first: String) throws -> String {
        let help = try String(contentsOf: IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("cmd/main/screens.mbt"), encoding: .utf8)
        let lines = help.components(separatedBy: "\n").map { $0.replacingOccurrences(of: #"^\s*#\|"#, with: "", options: .regularExpression) }
        XCTAssertEqual(lines.filter { $0 == first }.count, 1, first)
        let start = try XCTUnwrap(lines.firstIndex(of: first), first)
        return try lines[start..<XCTUnwrap(lines[start...].firstIndex(of: "```"))].joined(separator: "\n")
    }

    /// The starter with its first screen the drawing of `tide-xcode help
    /// screens`, The states of a drawing, by the help's own code: a windmill,
    /// its words `beside` it and at an accessibility size `under` it; and in
    /// dark a tool's `figure` in the upper part of the phone's column. The
    /// drawing here is a ground with two red marks near its leading edge, at
    /// a quarter and three quarters of its height, which tell its frame.
    static func copyWithHelpsDrawing() throws -> URL {
        let copy = try Self.copy(of: IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app"))
        let screens = copy.appendingPathComponent("Sources/TideStarterApp/Screens.swift")
        var text = try String(contentsOf: screens, encoding: .utf8)
        /// Puts `code` in place of what starts with `first` and ends with `last`.
        func put(_ code: String, from first: String, through last: String) throws {
            let start = try XCTUnwrap(text.range(of: first), first)
            let end = try XCTUnwrap(text.range(of: last, range: start.upperBound..<text.endIndex), last)
            text.replaceSubrange(start.lowerBound..<end.upperBound, with: code)
        }
        try put("Self.placing(shown,", from: "Self.placing(", through: "content,")
        try put("""
            private let beside = false
            @Environment(\\.colorScheme) private var scheme
            @ViewBuilder private var shown: some View {
                if scheme == .dark {
                    GeometryReader { room in
                        ScrollView { VStack { figure(height: room.whole * 0.38); Text(verbatim: "12") } }
                    }
                } else { content }
            }
        \(helpsCode(from: "@ViewBuilder private func figure(height: CGFloat?) -> some View {"))
        \(helpsCode(from: "@ViewBuilder private var content: some View {"))

        """, from: "    @ViewBuilder private var content: some View {\n", through: "\n    }\n")
        try put(helpsCode(from: "case .loaded(let items) where items.isEmpty:") + "\ncase .loaded:\n", from: "        case .loaded(let items) where items.isEmpty:\n", through: "            }\n        case .loaded:\n")
        try put("        case .failed(", from: "                .frame(maxWidth: .infinity, maxHeight: .infinity)\n", through: "        case .failed(")
        try put("_ symbol: String?, _ title: Text, _ description: Text", from: "_ symbol: String, _ title: Text", through: ", _ description: Text")
        try put(helpsCode(from: "VStack(spacing: DesignTokens.Spacing.s) {") + "\n    }\n", from: "        ContentUnavailableView {\n            stateHeading(symbol, title)\n", through: "\n    }\n")
        try (text + """

        extension View {
        \(helpsCode(from: "/// The words in the room the drawing leaves at its trailing side, `room` of"))
        }
        \(helpsCode(from: "extension GeometryProxy {"))
        extension DesignTokens.Colors { static let millSky = Color.yellow }
        typealias Mat = Mill
        struct Mill: View {
            let items: [Item]
            var body: some View {
                GeometryReader { room in
                    Color.yellow
                    ForEach([0.25, 0.75], id: \\.self) { share in
                        Color(red: 1, green: 0, blue: 0).frame(width: 8, height: 8).position(x: 6, y: room.size.height * share)
                    }
                }
            }
        }
        struct PartNames: View {
            let items: [Item]
            let send: (AppAction) -> Void
            var body: some View { VStack { ForEach(items) { Text(verbatim: $0.title) } } }
        }

        """).write(to: screens, atomically: true, encoding: .utf8)
        return copy
    }

    /// The starter with the composer `tide-xcode help screens` gives a
    /// conversation docked under its opened item, the code read from the
    /// help itself, only `.semantic` added (`detail.reply`, `detail.send`),
    /// and over it SwiftUI's own field in a pill, `bare`. Its words are in
    /// the catalog in the starter's two languages. Both hold `draft`.
    static func copyWithHelpsComposer(draft: String = "") throws -> URL {
        var composer = try helpsCode(from: "struct Composer: View {")
        for (view, id) in [("ComposerField(prompt: prompt, text: $draft, send: send)", "detail.reply"), (#".accessibilityLabel(Text("Send", bundle: .module))"#, "detail.send")] {
            XCTAssertTrue(composer.contains(view), composer)
            composer = composer.replacingOccurrences(of: view, with: "\(view).semantic(\"\(id)\")")
        }
        let copy = try Self.copy(of: IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app"))
        let app = copy.appendingPathComponent("Sources/TideStarterApp")
        let screens = app.appendingPathComponent("Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let after = "        #if !os(macOS)\n        .toolbar {\n            ToolbarItem(placement: .primaryAction) { edit }\n"
        XCTAssertTrue(text.contains(after), after)
        try (text.replacingOccurrences(of: after, with: """
                .safeAreaInset(edge: .bottom) {
                    VStack(spacing: 0) {
                        TextField("Bare", text: .constant(\(String(reflecting: draft)))).textFieldStyle(.plain).accessibilityIdentifier("bare")
                            .frame(minHeight: 44).padding(.horizontal, 16).background(Capsule().fill(DesignTokens.Colors.surfaceRow))
                        Composer(draft: .constant(\(String(reflecting: draft))), send: {})
                    }
                }

        """ + after) + "\n" + composer + "\n").write(to: screens, atomically: true, encoding: .utf8)
        let catalog = app.appendingPathComponent("Localizable.xcstrings")
        var table = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: catalog)) as? [String: Any])
        var strings = try XCTUnwrap(table["strings"] as? [String: Any])
        for (key, words) in [("Reply", "回复"), ("Send", "发送")] {
            strings[key] = ["localizations": ["zh-Hans": ["stringUnit": ["state": "translated", "value": words]]]]
        }
        table["strings"] = strings
        try JSONSerialization.data(withJSONObject: table).write(to: catalog)
        return copy
    }

    /// The reference prototype, copied, its runtime named by its absolute path.
    static func copyOfTasks() throws -> URL {
        let copy = try Self.copy(of: HostTests.package)
        let manifest = copy.appendingPathComponent("Package.swift")
        let text = try String(contentsOf: manifest, encoding: .utf8)
        try text.replacingOccurrences(of: "path: \"../..\"", with: "path: \"\(IOSHost.runtimePackage.path)\"").write(to: manifest, atomically: true, encoding: .utf8)
        return copy
    }

    @discardableResult
    func ok(_ command: HostCommand, file: StaticString = #filePath, line: UInt = #line) -> HostReply {
        let reply = host.handle(command)
        XCTAssertNil(reply.error, "\(command.command): \(reply.error ?? "")", file: file, line: line)
        return reply
    }

    func capture(_ session: String, _ name: String) -> Capture {
        ok(HostCommand(.capture, session: session, path: out.appendingPathComponent("\(name).png").path)).capture!
    }

    func controls(_ session: String) -> [Control] { ok(HostCommand(.controls, session: session)).controls! }

    func wheel(_ session: String, x: Double, y: Double, dy: Double) -> HostCommand {
        var command = HostCommand(.wheel, session: session)
        (command.x, command.y, command.dy) = (x, y, dy)
        return command
    }

    func control(_ session: String, _ id: String) -> Control? { controls(session).first { $0.id == id } }

    func testOnlyTheSceneIsDrawnAtTheVariantsSizeByIOSOnThisMac() throws {
        XCTAssertEqual(host.runtime.iOSAppOnMac, host.device == nil, "on this Mac, or the device itself")
        XCTAssertTrue(["iOS ", "iPadOS "].contains { host.runtime.system.hasPrefix($0) }, host.runtime.system)
        XCTAssertEqual(host.handle(HostCommand(.catalog)).runtime, host.runtime, "catalog answers the runtime")
        ok(HostCommand(.open, session: "a", scenario: "list-loaded", variant: "iphone-light"))
        ok(HostCommand(.open, session: "b", scenario: "list-loaded", variant: "ipad-light"))
        let iphone = capture("a", "iphone"), ipad = capture("b", "ipad")
        XCTAssertEqual([iphone.width, iphone.height, ipad.width, ipad.height], [786, 1704, 1640, 2360], "the variant's points at 2x, no window around them")
        XCTAssertEqual(iphone.approximations.contains { $0.hasPrefix("iOS's UIKit and SwiftUI on a Mac with Apple silicon") }, host.device == nil, "\(iphone.approximations)")
        XCTAssertTrue(FileManager.default.fileExists(atPath: iphone.path), "the sandboxed app's frame is written on the Mac")
        XCTAssertEqual(iphone.revision, try SceneHost.digest(IOSHostTests.tasks!))
    }

    /// `tide-host build` on the iOS host: what the app is made of built, no
    /// app launched or identifier claimed, and the runtime named as the app
    /// measures it at launch.
    func testABuildAheadClaimsNoIdentifierAndNamesTheRuntimeTheAppReports() throws {
        let mine = { Claims.shared.all().filter { $0.value.owner == getpid() } }
        let (before, ran) = (mine(), Command.ran.count)
        let known = try IOSHost.prepare(package: IOSHostTests.tasks!, product: "TasksScenes", scratch: IOSHostTests.scratch.appendingPathComponent("ahead"))
        XCTAssertEqual(mine(), before)
        XCTAssertFalse(Command.ran.dropFirst(ran).contains { $0.first == "open" }, "no app launched")
        XCTAssertEqual([known.system, known.idiom, "\(known.iOSAppOnMac)"], [host.runtime.system, host.runtime.idiom, "\(host.runtime.iOSAppOnMac)"])
    }

    /// `tide-host captures` and `replay` on the iOS host: every iPhone and
    /// iPad variant drawn by iOS, named iOS, each Mac variant left
    /// uncovered for the macOS host; the replay the macOS host's semantics.
    func testCapturesAndTheReplayRunOnTheIOSHostThroughItsCommands() throws {
        // A project of iOS and macOS, no iPadOS: no iPad capture, none owed.
        let manifest = try Captures.write(host, to: out, targets: ["iOS", "macOS"])
        XCTAssertEqual(manifest.host, "iOS")
        XCTAssertEqual(manifest.revision, try SceneHost.digest(IOSHostTests.tasks!))
        XCTAssertFalse(manifest.captures.contains { $0.platform == "iPad" } || manifest.uncovered.contains { $0.platform == "iPad" })
        // Each appearance at the base size; xxxLarge drawn only where text
        // grows, else owed with why.
        XCTAssertEqual(Set(manifest.captures.map(\.variant)), host.runtime.textScales ? ["iphone-light", "iphone-dark", "iphone-xxl"] : ["iphone-light", "iphone-dark"])
        XCTAssertEqual(manifest.uncovered.map(\.variant), ["mac-light", "mac-dark"] + (host.runtime.textScales ? [] : ["iphone-xxl"]))
        XCTAssertTrue(host.runtime.textScales || manifest.uncovered[2].reason.contains("this runtime draws every text size as Large"), manifest.uncovered.last?.reason ?? "")
        XCTAssertTrue(manifest.captures.allSatisfy { $0.host == "iOS" && $0.platform != "Mac" }, "\(manifest.captures.map { ($0.platform, $0.host) })")
        XCTAssertTrue(manifest.captures.allSatisfy { FileManager.default.fileExists(atPath: $0.path) })
        XCTAssertTrue(manifest.uncovered[0].reason.contains("run this one on the macOS host"), manifest.uncovered[0].reason)
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.appendingPathComponent("list-loaded/mac-light.png").path))

        let replay = try Replay.run(host)
        XCTAssertEqual(replay.scenarios.map(\.id), host.catalog.scenarios.map(\.id))
        XCTAssertEqual(replay.revision, manifest.revision)
        XCTAssertEqual(replay.host, "iOS")
        XCTAssertEqual(replay.scenarios.first { $0.id == "add-task" }?.ends, "list")
    }

    /// An Arabic variant is drawn as on an iPad or iPhone set to Arabic: the
    /// split view's sidebar, the navigation bar's title and item, and a
    /// presented sheet's bar and rows are each where the English variant has
    /// them, mirrored; the English one, drawn again after it, is as it was.
    func testAnArabicIOSScreenItsBarsAndItsSheetAreTheEnglishOnesMirrored() throws {
        for (device, width, scenario, ids) in [
            ("iPad", 1032.0, "list-sidebar", ["sidebar", "All Tasks", "Settings", "tasks.add", "task-report"]),
            ("iPad", 1032.0, "compose", ["navigation-title", "Cancel", "Done"]),
            ("iPhone", 393.0, "list-loaded", ["navigation-title", "Settings", "tasks.add", "task-report"]),
            ("iPhone", 393.0, "compose", ["Cancel", "Done"]),
        ] {
            func drawn(_ locale: String) throws -> Capture {
                let variant = Variant("\(device)-\(locale)", platform: device, width: width, height: device == "iPad" ? 1376 : 852, locale: locale)
                return try Captures.capture(host, scenario, store: variant, to: out.appendingPathComponent("\(scenario)-\(variant.id).png").path)
            }
            let english = try drawn("en"), arabic = try drawn("ar")
            XCTAssertFalse(arabic.approximations.contains { $0.contains("left to right") }, "drawn whole: nothing said of its direction")
            XCTAssertEqual(try drawn("en").elements, english.elements, "\(device) \(scenario): English after Arabic")
            for id in ids {
                func frame(_ capture: Capture) throws -> [Double] {
                    try XCTUnwrap(capture.elements.first { [$0.id, $0.label].contains(id) }, "\(id): \(capture.elements.map { ($0.id, $0.label) })").frame
                }
                let en = try frame(english), ar = try frame(arabic)
                XCTAssertEqual(ar[0] + ar[2], width - en[0], accuracy: 1.5, "\(device) \(scenario) \(id): \(ar) against \(en)")
                XCTAssertEqual(ar[2], en[2], accuracy: 1.5, "\(device) \(scenario) \(id)")
            }
            // The sheet's row ends in its month, a word of another width.
            if scenario == "compose" {
                let en = try XCTUnwrap(english.elements.first { $0.id == "compose.due" }).frame
                let ar = try XCTUnwrap(arabic.elements.first { $0.id == "compose.due" }).frame
                XCTAssertEqual(ar[0], width - en[0] - en[2], accuracy: 1.5, "\(device): \(ar) against \(en)")
            }
        }
    }

    /// A store screenshot of an iPhone display, drawn by iOS: the display's
    /// points times its scale, opaque; a Mac display's is left to the
    /// macOS host.
    func testAStoreScreenshotOfAnIPhoneIsDrawnByIOSAtItsDisplaysPixelsOpaque() throws {
        let iphone = Variant("iphone-6.9", platform: "iPhone", width: 440, height: 956, locale: "en")
        let mac = Variant("mac", platform: "Mac", width: 1440, height: 900, locale: "en")
        let (phone, desk) = (out.appendingPathComponent("phone.png").path, out.appendingPathComponent("mac.png").path)
        let taken = try Screenshots.take(host, .init(shots: [
            .init(path: phone, scenario: "list-loaded", variant: iphone, scale: 3),
            .init(path: desk, scenario: "list-loaded", variant: mac, scale: 2),
        ]))
        XCTAssertEqual(taken.captures.map { [$0.width, $0.height, $0.scale] }, [[1320, 2868, 3]])
        XCTAssertEqual(taken.captures.map(\.host), ["iOS"])
        XCTAssertEqual(taken.uncovered.map(\.path), [desk], "the Mac shot is the macOS host's")
        XCTAssertFalse(FileManager.default.fileExists(atPath: desk))
        // IHDR's colour type at 25: 2 is RGB, no alpha.
        XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: phone))[25], 2)
    }

    func testAMacVariantIsRefusedNamingTheMacOSHost() {
        let refused = host.handle(HostCommand(.open, session: "a", scenario: "list-loaded", variant: "mac-light"))
        XCTAssertEqual(refused.error, Variant.standard.first { $0.id == "mac-light" }?.refusal(on: .iOS))
        XCTAssertTrue(refused.error?.contains("run this one on the macOS host") == true, refused.error ?? "")
        let catalog = host.handle(HostCommand(.catalog))
        XCTAssertEqual(catalog.catalog?.variants.map(\.platform).contains("Mac"), false, "the iOS host shows no Mac variant")
        XCTAssertEqual(catalog.uncovered?.map(\.variant).contains("mac-light"), true)
        XCTAssertNotNil(host.handle(HostCommand(.inspect, session: "a")).error, "nothing opened")
    }

    func testListAndDetailAreLaidOutForIPhoneCompactAndIPadRegular() {
        ok(HostCommand(.open, session: "a", scenario: "list-loaded", variant: "iphone-light"))
        ok(HostCommand(.open, session: "b", scenario: "list-loaded", variant: "ipad-light"))
        for (session, width) in [("a", 393), ("b", 820)] {
            let shown = controls(session).filter { !$0.traits.contains("offscreen") }
            XCTAssertEqual(shown.map(\.id), ["tasks.draft", "tasks.add", "task-groceries", "task-dentist", "task-report"], session)
            for control in shown {
                XCTAssertTrue(control.rect.x >= 0 && control.rect.x + control.rect.width <= width && control.rect.width > 0, "\(session) \(control.id) \(control.rect)")
            }
            let rows = shown.filter { $0.role == "row" }.map(\.rect)
            XCTAssertEqual(Set(rows.map(\.width)).count, 1, "rows share the list's width")
            XCTAssertEqual(zip(rows, rows.dropFirst()).map { $1.y - $0.y }, [rows[0].height, rows[0].height], "rows stack without gaps")
        }
        XCTAssertLessThan(control("a", "task-groceries")!.rect.width, control("b", "task-groceries")!.rect.width)
        ok(HostCommand(.scenario, session: "a", scenario: "detail"))
        let detail = controls("a").filter { !$0.traits.contains("offscreen") }
        XCTAssertEqual(detail.map(\.id), ["detail.title", "detail.toggle", "detail.delete"])
        XCTAssertEqual(detail.map(\.label), ["Buy groceries", "Mark as done", "Delete"])
        XCTAssertTrue(detail.allSatisfy { $0.rect.x + $0.rect.width <= 393 })
    }

    func testTextAtXXXLargeIsTheSameContentAndPendingWhereThisRuntimeDrawsItAsLarge() {
        ok(HostCommand(.open, session: "a", scenario: "detail", variant: "iphone-light"))
        ok(HostCommand(.open, session: "x", scenario: "detail", variant: "iphone-xxl"))
        let normal = capture("a", "normal"), large = capture("x", "xxl")
        XCTAssertEqual(normal.semantics, large.semantics, "the same content")
        let title = (control("a", "detail.title")!.rect, control("x", "detail.title")!.rect)
        if host.runtime.textScales {
            // On an iPhone 17 Pro Max (iOS 27.2.1) the title's Form row
            // keeps its 44 pt minimum at xxxLarge: its text grows inside it.
            XCTAssertGreaterThanOrEqual(title.1.height, title.0.height, "never shorter")
            ok(HostCommand(.scenario, session: "a", scenario: "list-loaded"))
            ok(HostCommand(.scenario, session: "x", scenario: "list-loaded"))
            let add = (control("a", "tasks.add")!.rect, control("x", "tasks.add")!.rect)
            XCTAssertGreaterThan(add.1.height, add.0.height, "text grows: a button is as tall as its label")
        } else {
            let pending = "text size xxxLarge asked, but this runtime draws every text size as Large (measured at launch): text growth and wrapping at xxxLarge stay pending on a device"
            XCTAssertTrue(large.approximations.contains(pending), "\(large.approximations)")
            XCTAssertFalse(normal.approximations.contains { $0.hasPrefix("text size") })
            XCTAssertEqual(title.0.height, title.1.height, "measured, not assumed: the title is as tall")
        }
    }

    func testFocusAndTypingGoThroughUIKitsTextInput() {
        ok(HostCommand(.open, session: "a", scenario: "list-loaded", variant: "iphone-light"))
        let focused = ok(HostCommand(.focus, session: "a", target: "tasks.draft"))
        XCTAssertEqual(focused.session?.presentation.focus, "tasks.draft")
        XCTAssertTrue(control("a", "tasks.draft")!.traits.contains("focused"))
        XCTAssertTrue(control("a", "tasks.add")!.traits.contains("disabled"))
        let typed = ok(HostCommand(.type, session: "a", target: "tasks.draft", text: "Milk"))
        XCTAssertEqual(typed.actions?.last, .object(["edit": .object(["text": .string("Milk")])]))
        XCTAssertEqual(typed.changed, ["tasks.add", "tasks.draft"])
        XCTAssertEqual(control("a", "tasks.draft")!.value, "Milk")
        // Return: UIKit's field commits its text, then the view submits.
        let submitted = ok(HostCommand(.type, session: "a", target: "tasks.draft", text: "\u{E007}"))
        XCTAssertEqual(submitted.actions?.last, .object(["add": .object([:])]))
        XCTAssertTrue(submitted.actions?.dropLast().allSatisfy { $0 == .object(["edit": .object(["text": .string("Milk")])]) } == true, "\(submitted.actions ?? [])")
        XCTAssertNotNil(control("a", "task-1"), "the view's own submit added it")
        ok(HostCommand(.type, session: "a", target: "tasks.draft", text: "x"))
        ok(HostCommand(.clear, session: "a", target: "tasks.draft"))
        XCTAssertEqual(control("a", "tasks.draft")!.value, "")
    }

    /// An input answers once iOS's window shows its effect: the two
    /// inspections after it read the tree it answered.
    func testAnInputAnswersTheSettledTreeThatTheInspectionsAfterItRead() {
        ok(HostCommand(.open, session: "a", scenario: "list-loaded", variant: "ipad-light"))
        for command in [
            HostCommand(.clear, session: "a", target: "tasks.draft"),
            HostCommand(.type, session: "a", target: "tasks.draft", text: "Plan the first two screens"),
            HostCommand(.press, session: "a", target: "tasks.add"),
            HostCommand(.type, session: "a", target: "tasks.draft", text: "Milk"),
        ] {
            let answered = ok(command).controls
            let (first, second) = (controls("a"), controls("a"))
            XCTAssertEqual(first, answered, "\(command.command) \(command.target ?? "")")
            XCTAssertEqual(second, first, "\(command.command) \(command.target ?? "")")
        }
        XCTAssertEqual(control("a", "tasks.draft")?.value, "Milk")
    }

    func testPressesAndTheWheelRunTheViewsOwnActions() {
        ok(HostCommand(.open, session: "a", scenario: "list-loaded", variant: "iphone-light"))
        let pressed = ok(HostCommand(.press, session: "a", target: "task-report"))
        XCTAssertEqual(pressed.actions, [.object(["open": .object(["id": .string("task-report")])])])
        XCTAssertEqual(pressed.session?.screen, "detail")
        XCTAssertEqual(host.handle(HostCommand(.press, session: "a", target: "nope")).refusal, .missingTarget)
        ok(HostCommand(.open, session: "b", scenario: "list-long", variant: "ipad-light"))
        XCTAssertFalse(control("b", "task-01")!.traits.contains("offscreen"))
        let wheeled = ok(wheel("b", x: 400, y: 600, dy: 800))
        XCTAssertEqual(wheeled.actions, [])
        XCTAssertTrue(control("b", "task-01")!.traits.contains("offscreen"), "scrolled away")
        XCTAssertFalse(control("b", "task-30")!.traits.contains("offscreen"))
        XCTAssertEqual(host.handle(wheel("b", x: 5000, y: 5000, dy: 10)).refusal, .missingTarget)
    }

    /// A row only its list's selection opens: its title takes no press. One
    /// the list does not let select, and a text, refuse theirs.
    func testAPressSelectsTheRowOfASelectableListAndOneNothingTakesIsRefused() throws {
        ok(HostCommand(.open, session: "a", scenario: "list-selection", variant: "ipad-light"))
        let before = try Pixels(capture("a", "before").path)
        for id in ["task-report", "task-groceries"] {
            let pressed = ok(HostCommand(.press, session: "a", target: id))
            XCTAssertEqual(pressed.actions, [.object(["open": .object(["id": .string(id)])])])
            XCTAssertEqual(pressed.session?.screen, "detail")
            XCTAssertTrue(pressed.changed!.contains("detail.title"))
            let drawn = try Pixels(capture("a", id).path)
            XCTAssertEqual(controls("a").filter { $0.role == "row" && drawn.refills($0, since: before) }.map(\.id), [id], "its row alone is drawn selected")
        }
        for id in ["task-dentist", "detail.title"] {
            XCTAssertEqual(host.handle(HostCommand(.press, session: "a", target: id)).refusal, .notInteractable, id)
        }
    }

    func testTwoSessionsAreIsolatedAndAScenarioResetsOne() throws {
        ok(HostCommand(.open, session: "a", scenario: "list-loaded", variant: "iphone-light"))
        ok(HostCommand(.open, session: "b", scenario: "list-loaded", variant: "iphone-light"))
        let start = ok(HostCommand(.inspect, session: "b")).session!.run
        let before = try Pixels(capture("b", "before").path)
        ok(HostCommand(.type, session: "a", target: "tasks.draft", text: "Only in a"))
        ok(HostCommand(.press, session: "a", target: "tasks.add"))
        XCTAssertTrue(try Pixels(capture("b", "after").path).same(as: before), "b is drawn as it was")
        XCTAssertEqual(ok(HostCommand(.inspect, session: "b")).session!.run, start)
        XCTAssertNotNil(control("a", "task-1"))
        let reset = ok(HostCommand(.scenario, session: "a", scenario: "list-loaded")).session!
        XCTAssertEqual(reset.run, start, "the scenario's start again")
        ok(HostCommand(.close, session: "a"))
        XCTAssertEqual(host.handle(HostCommand(.inspect, session: "a")).error, "no session a; open ones are b")
        XCTAssertTrue(try Pixels(capture("b", "last").path).same(as: before))
    }

    /// A saved edit relaunches the app built from it: each session opens
    /// again on its run where the new state reads it, else on its
    /// scenario's start with the reason.
    func testAnEditRelaunchesTheAppKeepingEachRunThatStillReads() throws {
        let plan = try EditPlan(IOSHostTests.tasks!, product: "TasksScenes", shown: ["Add"])
        defer {
            plan.restore()
            _ = host.reload()
        }
        ok(HostCommand(.open, session: "a", scenario: "list-loaded", variant: "iphone-light"))
        ok(HostCommand(.type, session: "a", target: "tasks.draft", text: "Keep me"))
        ok(HostCommand(.focus, session: "a", target: "tasks.draft"))
        // A session given its variant whole, one the catalog does not name.
        var whole = HostCommand(.open, session: "b", scenario: "list-loaded")
        whole.store = Variant("iphone-6.3-dark-es-large", platform: "iPhone", width: 402, height: 874, dark: true, locale: "es")
        ok(whole)
        let pid = host.pid
        try plan.view(0)()
        let viewEdit = host.reload()
        XCTAssertNil(viewEdit.error)
        XCTAssertNotEqual(host.pid, pid, "a new app")
        XCTAssertEqual(viewEdit.sessions, [.init(session: "a", kept: true), .init(session: "b", kept: true)])
        XCTAssertEqual(ok(HostCommand(.close, session: "b")).session?.variant, "iphone-6.3-dark-es-large", "opened again in its own variant")
        XCTAssertEqual(control("a", "tasks.add")?.label, "Add 1", "the edit is drawn")
        XCTAssertEqual(control("a", "tasks.draft")?.value, "Keep me", "the run carried over")
        XCTAssertEqual(ok(HostCommand(.inspect, session: "a")).session?.presentation.focus, "tasks.draft")

        try plan.compatible()
        XCTAssertEqual(host.reload().sessions, [.init(session: "a", kept: true)])
        try plan.incompatible()
        let reset = host.reload().sessions
        XCTAssertEqual(reset.map(\.kept), [false])
        XCTAssertTrue(reset[0].reset?.contains("reset to the start of list-loaded") == true, "\(reset)")
        XCTAssertEqual(control("a", "tasks.draft")?.value, "")
    }

    /// The copy's detail screen with `body` in place of its Form's first
    /// line, the title, rebuilt and relaunched; `undo` puts it back.
    func detail(drawing body: String) throws -> () -> Void {
        let screens = IOSHostTests.tasks!.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        try text.replacingOccurrences(of: title, with: body).write(to: screens, atomically: true, encoding: .utf8)
        let edited = host.reload()
        XCTAssertNil(edited.error, "the edit: \(edited.error ?? "")")
        return {
            try? text.write(to: screens, atomically: true, encoding: .utf8)
            let undone = self.host.reload()
            XCTAssertNil(undone.error, "put back: \(undone.error ?? "")")
        }
    }

    /// A `.sheet` is drawn into the capture of the window it is presented
    /// over, on iPad inset from both its sides and on iPhone across its
    /// width, and its elements are read with the window's, where it is
    /// drawn: UIKit presents it in the session's own window, which `png`
    /// draws whole.
    func testAPresentedSheetIsDrawnIntoAnIPadAndAnIPhoneCaptureWithItsElements() throws {
        let undo = try detail(drawing: """
                    Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)
                        .sheet(isPresented: .constant(true)) {
                            VStack(spacing: 0) {
                                Color(red: 1, green: 0, blue: 0).frame(height: 200)
                                TextField("Name", text: .constant("Soup")).accessibilityIdentifier("sheet.name")
                                Spacer()
                            }
                        }

        """)
        defer { undo() }
        for (session, variant) in [("a", "ipad-light"), ("b", "iphone-light")] {
            ok(HostCommand(.open, session: session, scenario: "detail", finished: true, variant: variant))
            let captured = capture(session, variant)
            XCTAssertNil(captured.undrawn, "\(variant): \(captured.undrawn ?? [])")
            let field = try XCTUnwrap(captured.elements.first { $0.id == "sheet.name" }, "\(variant): \(captured.elements.map(\.id))")
            XCTAssertEqual(field.text, "Soup", variant)
            let (x, y, width) = (field.frame[0], field.frame[1], field.frame[2])
            XCTAssertGreaterThan(y, 100, "\(variant): the field below the sheet's red: \(field.frame)")
            let pixels = try Pixels(captured.path)
            let red = pixels.within(x: x + width / 2 - 20, y: y - 120, width: 40, height: 40)
            XCTAssertTrue(red.allSatisfy { $0.red > 0.9 && $0.green < 0.2 && $0.blue < 0.2 }, "\(variant): the sheet's red above its field at \(field.frame)")
            if variant == "ipad-light" {
                XCTAssertGreaterThan(x, 0, "inset from the window's left edge: \(field.frame)")
                XCTAssertEqual(x + width / 2, 410, accuracy: 1, "centered in the 820-point window: \(field.frame)")
            }
        }
    }

    /// A session's first frame is the settled one: a sidebar's selected row
    /// draws its fill at once as it does in every frame after, so the frame
    /// `captures` takes is the one a Moonlight session shows.
    func testASessionsFirstFrameDrawsASelectedSidebarRowAsEveryLaterOneDoes() throws {
        let undo = try detail(drawing: """
                    NavigationSplitView(columnVisibility: .constant(.all)) {
                        List(selection: .constant(Optional("one"))) {
                            ForEach(["one", "two"], id: \\.self) { name in NavigationLink(value: name) { Text(name) } }
                        }
                    } detail: { Text("One") }

        """)
        defer { undo() }
        for session in ["a", "b", "x", "y", "z"] {
            ok(HostCommand(.open, session: session, scenario: "detail", finished: true, variant: "ipad-light"))
            let first = try Pixels(capture(session, "first").path)
            XCTAssertTrue(try Pixels(capture(session, "second").path).same(as: first), session)
            ok(HostCommand(.close, session: session))
        }
    }

    /// A scene that crashes the app: the error names the crash macOS
    /// reported, its exception and frames, and the scenario and variant
    /// being drawn, never only the console's last warning.
    func testASceneThatCrashesTheAppNamesTheCrashAndTheScenario() throws {
        let undo = try detail(drawing: "            let _: Int = { () -> Int in fatalError(\"drawn to crash\") }()\n")
        defer { undo() }
        let crashed = host.handle(HostCommand(.open, session: "a", scenario: "detail", variant: "iphone-light"))
        let error = try XCTUnwrap(crashed.error)
        XCTAssertTrue(error.hasPrefix("the iOS host's app has ended in `open`, of session a, scenario detail, variant iphone-light: EXC_"), error)
        XCTAssertTrue(error.contains("crashed thread: "), error)
        XCTAssertTrue(error.contains("TaskDetailScreen"), "its own frame named: \(error)")
        XCTAssertTrue(error.contains("report: \(CrashReport.directory.path)/\(IOSHostTests.named)-"), error)
    }

    /// A scenario whose drawing crashes the app costs `captures` only
    /// itself: named in `crashed` with the crash and its report, the app
    /// launched again, every other scenario drawn.
    func testAScenarioThatCrashesTheAppCostsCapturesOnlyItself() throws {
        let undo = try detail(drawing: "            let _: Int = { () -> Int in fatalError(\"drawn to crash\") }()\n")
        defer { undo() }
        let manifest = try Captures.write(host, to: out, targets: ["iOS"])
        XCTAssertEqual(Array(manifest.crashed.keys), ["detail"])
        let crash = manifest.crashed["detail"] ?? ""
        XCTAssertTrue(crash.contains("scenario detail"), crash)
        XCTAssertTrue(crash.contains("report: \(CrashReport.directory.path)/\(IOSHostTests.named)-"), crash)
        XCTAssertFalse(manifest.captures.contains { $0.scenario == "detail" })
        XCTAssertEqual(Set(manifest.captures.map(\.scenario)), Set(host.catalog.scenarios.map(\.id).filter { $0 != "detail" }))
    }

    /// iOS's SwiftUI on this Mac recurses without end drawing a `Stepper`
    /// in an iPhone variant, whose phone idiom is a trait override on a
    /// process of the iPad idiom, and the app ends at the main thread's
    /// stack guard; an iPad variant draws it (docs/adr/0021-captures.md):
    /// the error names it.
    func testAStepperEndsTheAppInAnIPhoneVariantOnThisMacAndAnIPadVariantDrawsIt() throws {
        let undo = try detail(drawing: "            Stepper(value: .constant(3), in: 0...10) { Text(\"Page 3 of 10\") }\n")
        defer { undo() }
        ok(HostCommand(.open, session: "b", scenario: "detail", variant: "ipad-light"))
        _ = host.handle(HostCommand(.close, session: "b"))
        let opened = host.handle(HostCommand(.open, session: "a", scenario: "detail", variant: "iphone-light"))
        guard host.runtime.iOSAppOnMac else { return XCTAssertNil(opened.error, "a device draws it") }
        let error = try XCTUnwrap(opened.error)
        XCTAssertTrue(error.hasPrefix("the iOS host's app has ended in `open`, of session a, scenario detail, variant iphone-light: EXC_BAD_ACCESS (SIGSEGV)"), error)
        XCTAssertTrue(error.contains("stack guard"), error)
    }

    /// Closing the host ends its app and leaves no keychain, key or build of
    /// the app behind.
    func testClosingEndsTheAppAndLeavesNothingBehind() throws {
        let scratch = IOSHostTests.scratch.appendingPathComponent("closed")
        let keychains = try Command.run(["security", "list-keychains", "-d", "user"]).output
        let closed = try IOSHost(package: IOSHostTests.tasks!, product: "TasksScenes", scratch: scratch)
        XCTAssertNotEqual(closed.bundleID, host.bundleID, "two hosts at once, each its own app")
        let pid = try XCTUnwrap(closed.pid)
        XCTAssertNil(closed.handle(HostCommand(.open, session: "a", scenario: "list-loaded")).error)
        XCTAssertEqual(kill(pid, 0), 0, "running")
        let signing = try FileManager.default.contentsOfDirectory(atPath: scratch.appendingPathComponent("app-0").path).filter { $0.hasPrefix("signing-") }
        XCTAssertEqual(signing, [], "each signing's keychain is gone as it ends")
        closed.close()
        XCTAssertNotEqual(kill(pid, 0), 0, "ended")
        XCTAssertFalse(FileManager.default.fileExists(atPath: scratch.path))
        XCTAssertEqual(try Command.run(["security", "list-keychains", "-d", "user"]).output, keychains, "the search list untouched")
        XCTAssertEqual(Command.ran.filter { $0.contains { $0.contains("simctl") || $0.contains("Simulator") } }, [])
    }

    /// `tide-host serve --platform iOS` killed with SIGKILL, nothing of it
    /// ending its app: the app ends within seconds, its input ended with
    /// its host.
    func testTheAppEndsWhenItsServeIsKilled() throws {
        let binary = Bundle(for: HostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        let process = Process()
        process.executableURL = binary
        process.arguments = ["serve", "--platform", "iOS", "--package", IOSHostTests.tasks!.path, "--product", "TasksScenes"]
        let (stdin, stdout) = (Pipe(), Pipe())
        (process.standardInput, process.standardOutput) = (stdin, stdout)
        try process.run()
        defer { if process.isRunning { process.terminate() } }
        let ready = try XCTUnwrap(Lines(stdout.fileHandleForReading).next(within: 900), "serve said nothing")
        let pid = try XCTUnwrap(try JSONDecoder().decode(HostReply.self, from: Data(ready.utf8)).runtime?.pid, ready)
        XCTAssertEqual(kill(pid, 0), 0, "its app runs")
        kill(process.processIdentifier, SIGKILL)
        let deadline = Date().addingTimeInterval(5)
        while kill(pid, 0) == 0, Date() < deadline { usleep(50_000) }
        XCTAssertNotEqual(kill(pid, 0), 0, "the app ended within 5 s of its host")
    }

    /// The evidence's fields the taste rules read, each from iOS's own
    /// drawing: the prominent action, a heading, the navigation bar, a
    /// pushed level's back button and, on iPad, the sidebar, every
    /// element's frame in the window's points.
    func testEachCaptureCarriesTheElementsTheTasteRulesRead() {
        func elements(_ session: String, _ scenario: String, _ variant: String) -> [Element] {
            ok(HostCommand(.open, session: session, scenario: scenario, finished: true, variant: variant))
            defer { _ = host.handle(HostCommand(.close, session: session)) }
            return capture(session, "\(scenario)-\(variant)").elements
        }
        let failure = elements("a", "list-failure", "iphone-light")
        assertTasteFields(failure: failure, list: elements("a", "list-loaded", "iphone-light"), detail: elements("a", "detail", "iphone-light"))
        let bar = failure.first { $0.role == "toolbar" }
        XCTAssertEqual(bar.map { [$0.frame[0], $0.frame[2]] }, [0, 393], "the navigation bar, across the window: \(failure)")
        // The sheet's `.confirmationAction`, drawn as the bar's bold Done,
        // is its prominent action; its Cancel is not.
        let compose = elements("a", "compose", "iphone-light")
        func button(_ label: String) -> Element? { compose.first { $0.role == "button" && $0.label == label } }
        XCTAssertEqual([button("Done")?.prominent, button("Cancel")?.prominent], [true, false], "\(compose)")
        let split = elements("b", "list-sidebar", "ipad-light")
        let sidebar = split.first { $0.role == "sidebar" }
        XCTAssertEqual(sidebar.map { $0.frame[0] }, 0, "the leading column: \(split)")
        XCTAssertLessThan(sidebar?.frame[2] ?? 820, 410)
        XCTAssertNil(elements("x", "list-sidebar", "iphone-light").first { $0.role == "sidebar" }, "collapsed on a compact iPhone")
    }

    /// `tide-host captures --platform iOS` on the reference prototype, its
    /// app on this Mac as `host`'s is, not in a simulator, where `captures`
    /// runs it unasked; and the pid of the app it launched, once its claim
    /// names it; nil when it ended first.
    func capturing() throws -> (Process, app: Int32?) {
        let process = Process()
        process.executableURL = Bundle(for: HostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        process.arguments = ["captures", "--platform", "iOS", "--runtime", "mac", "--package", IOSHostTests.tasks!.path, "--product", "TasksScenes", "--out", out.path]
        process.standardOutput = FileHandle.nullDevice
        try process.run()
        let deadline = Date().addingTimeInterval(600)
        while process.isRunning, Date() < deadline {
            if let app = Claims.shared.all().values.first(where: { $0.owner == process.processIdentifier })?.app { return (process, app) }
            usleep(100_000)
        }
        return (process, nil)
    }

    /// The heavy queue ends a run past its hold with SIGTERM: the run ends
    /// its app on its way out, mid-capture, and leaves no tide-ios-host.
    func testARunEndedByTERMMidCaptureLeavesNoAppBehind() throws {
        guard host.device == nil else { throw XCTSkip("a device's app is ended by devicectl") }
        let (process, app) = try capturing()
        let pid = try XCTUnwrap(app, "the run launched its app")
        // Mid-capture: after its first capture is written, before its manifest.
        // Each is `<scenario>/<variant>.png` (`Captures`).
        while process.isRunning, !((try? FileManager.default.subpathsOfDirectory(atPath: out.path)) ?? []).contains(where: { $0.hasSuffix(".png") }) {
            usleep(20_000)
        }
        kill(process.processIdentifier, SIGTERM)
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 128 + SIGTERM, "ended by TERM, not finished")
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.appendingPathComponent("manifest.json").path), "mid-capture")
        XCTAssertNotEqual(kill(pid, 0), 0, "its app ended")
        XCTAssertEqual(try Command.run(["pgrep", "-f", "tide-ios-host"]).output.split(separator: "\n").filter { $0 == "\(pid)" }, [])
    }

    /// A run killed outright, its app stopped, leaves the app under its identifier:
    /// the next run on it takes it back, ending that app, and launches its
    /// own.
    func testAnIdentifierWhoseRunWasKilledIsTakenBackByTheNext() throws {
        guard host.device == nil else { throw XCTSkip("a device runs one app, ending the last") }
        let (process, app) = try capturing()
        let stale = try XCTUnwrap(app, "the run launched its app")
        // Stopped, it cannot end itself at the end of its input: an app that
        // outlives its run some other way.
        kill(stale, SIGSTOP)
        kill(process.processIdentifier, SIGKILL)
        process.waitUntilExit()
        XCTAssertEqual(kill(stale, 0), 0, "SIGKILL leaves a stopped app running")
        let held = try XCTUnwrap(NSRunningApplication(processIdentifier: stale)?.bundleIdentifier)
        let directory = IOSHostTests.scratch.appendingPathComponent("taken-back")
        let (launched, bundleID, _) = try IOSHost.launch([held], on: nil, in: directory) {
            try IOSHost.assemble(self.host.builder, self.host.app, self.host.signing, bundleID: $0, revision: "taken-back", in: directory)
        }
        defer {
            launched.end()
            Claims.shared.release(bundleID)
        }
        XCTAssertEqual(bundleID, held)
        XCTAssertNotEqual(kill(stale, 0), 0, "the stale app ended")
        XCTAssertNotEqual(launched.runtime.pid, stale)
        XCTAssertEqual(launched.catalog, host.catalog, "it draws the prototype")
    }
}

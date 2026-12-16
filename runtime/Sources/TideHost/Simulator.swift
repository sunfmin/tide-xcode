#if os(macOS)
import Foundation
import TideScene

/// An iOS simulator the iOS host's captures draw in: one per device class,
/// `tide-xcode iPhone` and `tide-xcode iPad`, made once on the newest iOS
/// runtime installed and kept booted between runs, so a run only installs
/// and launches the iOS host's app in it. It runs while the Mac's session
/// is locked, where the iOS host's app on the Mac gets no window, and its
/// text grows with the text size (docs/adr/0017-ios-host.md).
public struct Simulator: Equatable, Sendable {
    public var udid: String
    /// The device class it stands for, as `Variant.platform` names it:
    /// `iPhone` or `iPad`.
    public var family: String

    public init(udid: String, family: String) {
        self.udid = udid
        self.family = family
    }

    /// The name of the kept simulator of `family`.
    public static func name(_ family: String) -> String { "tide-xcode \(family)" }

    /// The kept simulator of `family`, made when there is none and booted
    /// when it is not: what every capture run of it shares. Never shut down.
    public static func kept(_ family: String) throws -> Simulator {
        let listed = try simctl(["list", "-j", "devices", "available"])
        let simulator: Simulator
        if let found = try find(family, in: Data(listed.utf8)) {
            simulator = found
        } else {
            let runtimes = try simctl(["list", "-j", "runtimes", "available"])
            guard let (runtime, type) = try newest(family, in: Data(runtimes.utf8)) else {
                throw HostError.refused("no iOS simulator runtime with an \(family) is installed: install one in Xcode › Settings › Components, or capture on the iOS host's app on the Mac (`--runtime mac`)")
            }
            let udid = try simctl(["create", name(family), type, runtime]).trimmingCharacters(in: .whitespacesAndNewlines)
            simulator = Simulator(udid: udid, family: family)
        }
        try simulator.boot()
        return simulator
    }

    /// The kept simulator of `family` that `simctl list -j devices` lists,
    /// on the newest runtime that holds one.
    static func find(_ family: String, in listed: Data) throws -> Simulator? {
        struct Listed: Decodable {
            struct Device: Decodable { var name: String; var udid: String }
            var devices: [String: [Device]]
        }
        let devices = try JSONDecoder().decode(Listed.self, from: listed).devices
        for runtime in devices.keys.sorted(by: { $0.compare($1, options: .numeric) == .orderedDescending }) {
            if let device = devices[runtime]?.first(where: { $0.name == name(family) }) { return Simulator(udid: device.udid, family: family) }
        }
        return nil
    }

    /// The newest iOS runtime `simctl list -j runtimes` lists, with the
    /// first device type of `family` it supports: what a kept simulator is
    /// made of.
    static func newest(_ family: String, in listed: Data) throws -> (runtime: String, type: String)? {
        struct Listed: Decodable {
            struct Runtime: Decodable {
                struct DeviceType: Decodable { var identifier: String; var productFamily: String }
                var identifier: String
                var version: String
                var platform: String?
                var supportedDeviceTypes: [DeviceType]?
            }
            var runtimes: [Runtime]
        }
        let runtimes = try JSONDecoder().decode(Listed.self, from: listed).runtimes
            .filter { $0.platform == "iOS" }
            .sorted { $0.version.compare($1.version, options: .numeric) == .orderedDescending }
        for runtime in runtimes {
            if let type = runtime.supportedDeviceTypes?.first(where: { $0.productFamily == family }) { return (runtime.identifier, type.identifier) }
        }
        return nil
    }

    /// Boots it unless it runs, and waits until it has booted.
    func boot() throws {
        let booted = try Command.simulate(["boot", udid])
        // "Unable to boot device in current state: Booted".
        guard booted.status == 0 || booted.output.contains("current state: Booted") else {
            throw HostError.load("the simulator \(Simulator.name(family)) (\(udid)) did not boot: \(booted.output.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
        _ = try Simulator.simctl(["bootstatus", udid, "-b"])
    }

    /// Turns the `unused` services off and restarts it, when one is still
    /// on: the simulator keeps them off from then on. The run that calls
    /// it holds the simulator's claim, so no other draws there. A service
    /// that will not go off costs memory alone, and the captures are drawn.
    func trim() throws {
        let off = { () throws -> Set<String> in
            let said = try Simulator.simctl(["spawn", udid, "launchctl", "print-disabled", "system"])
            return Set(said.split(separator: "\n").filter { $0.hasSuffix("=> disabled") }.compactMap { $0.split(separator: "\"").dropFirst().first.map(String.init) })
        }
        let before = try off()
        let on = Simulator.unused.filter { !before.contains($0) }
        guard !on.isEmpty else { return }
        for service in on { _ = try Command.simulate(["spawn", udid, "launchctl", "disable", "system/\(service)"]) }
        guard try off() != before else { return }
        _ = try Simulator.simctl(["shutdown", udid])
        try boot()
    }

    /// Installs `app`, unless the one installed under `bundleID` was built
    /// as it was: same `IOSHost.buildKey` in its Info.plist.
    func install(_ app: URL, bundleID: String) throws {
        let key = { (bundle: URL) in NSDictionary(contentsOf: bundle.appendingPathComponent("Info.plist"))?[IOSHost.buildKey] as? String }
        if let installed = try? Command.simulate(["get_app_container", udid, bundleID, "app"]), installed.status == 0,
           let mine = key(app), key(URL(fileURLWithPath: installed.output.trimmingCharacters(in: .whitespacesAndNewlines))) == mine {
            return
        }
        _ = try Simulator.simctl(["install", udid, app.path])
    }

    /// Launches `bundleID`, ending the one running, its stdio the pipes in
    /// `stdio` and its stderr `errors`; answers its pid on this Mac.
    func launch(_ bundleID: String, stdio: URL, errors: URL) throws -> Int32 {
        var environment = ProcessInfo.processInfo.environment
        environment["SIMCTL_CHILD_" + CommandLoop.stdioVariable] = stdio.path
        let said = try Command.simulate(["launch", "--terminate-running-process", "--stderr=\(errors.path)", udid, bundleID], environment: environment)
        // "dev.tidexcode.host: 92204".
        guard said.status == 0, let pid = said.output.split(separator: ":").last.flatMap({ Int32($0.trimmingCharacters(in: .whitespacesAndNewlines)) }) else {
            throw HostError.load("the iOS host's app did not launch in the simulator \(Simulator.name(family)) (\(udid)): \(said.output.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
        return pid
    }

    /// `xcrun simctl <arguments>`'s stdout; thrown when it fails.
    static func simctl(_ arguments: [String]) throws -> String {
        let ran = try Command.simulate(arguments, apart: true)
        guard ran.status == 0 else {
            throw HostError.load("`xcrun simctl \(arguments.joined(separator: " "))` failed: \((ran.errors + ran.output).trimmingCharacters(in: .whitespacesAndNewlines))")
        }
        return ran.output
    }
}

extension Simulator {
    /// The launchd services of iOS a kept simulator runs without, as no
    /// capture needs them: the home screen's widgets (`chronod`) and
    /// posters, Siri, sync, stores, health and the like. One whose clients
    /// ask again without end stays on, as `sleepd` does, or its client is
    /// off too (docs/adr/0025-simulator-captures.md, Trimmed).
    static let unused = """
        accessibility.axassetsd
        activityawardsd
        addressbooksyncd
        amsaccountsd
        amsengagementd
        ap.adprivacyd
        ap.promotedcontentd
        appstored
        AssetCacheLocatorService
        assetsd
        assetsubscriptiond
        assistant_cdmd
        assistant_service
        AuthenticationServicesCore.AuthenticationServicesAgent
        avatarsd
        brook.brookcompaniond
        businessservicesd
        calaccessd
        carkitd
        chronod
        cksharingmanagementd
        ClipServices.clipserviced
        cmfsyncagent
        companionappd
        corespeechd
        dataaccess.dataaccessd
        devicecheckd
        diagnosticextensionsd
        email.maild
        eventkitsyncd
        familycircled
        fileindexerd
        financed
        findmy.findmylocated
        fitcore
        fitnesscoachingd
        fitnessintelligenced
        GameController.gamecontrollerd
        gamed
        generativeexperiencesd
        geoanalyticsd
        healthappd
        healthd
        homed
        homeeventsd
        hybridsearchd
        icloudmailagent
        intelligencecontextd
        intelligenceflowd
        intelligenceplatformd
        itunesstored
        jetpackassetd
        MapKit.SnapshotService
        Maps.mapssyncd
        mediaanalysisd
        medialibraryd
        mobiletimerd
        modelcatalogd
        modelmanagerd
        nanotimekitcompaniond
        navd
        newsd
        NPKCompanionAgent
        parsec-fbf
        parsecd
        passd
        peopled
        photoanalysisd
        PosterBoard
        remindd
        replicatord
        revisiond
        routined
        Safari.passwordbreachd
        SafariBookmarksSyncAgent
        ScreenTimeAgent
        ScreenTimeSettingsAgent
        searchd
        siri.context.service
        siriactionsd
        siriinferenced
        siriknowledged
        sirittsd
        sociallayerd
        spotlightknowledged.updater
        suggestd
        textunderstandingd
        translationd
        tvremoted
        UsageTrackingAgent
        voicebankingd
        wcd
        weatherd
        WebBookmarks.webbookmarksd
        """.split(separator: "\n").map { "com.apple.\($0)" }
}

/// What `SimulatorHosts` asks of the host it starts in each simulator
/// beside `Hosting`.
@MainActor
public protocol SimulatorHosting: Hosting {
    /// The runtime the simulator's app reported at its launch.
    var runtime: HostRuntime { get }
    /// Builds the prototype again and relaunches the app on it.
    func reload() -> ReloadReport
    /// Ends the app.
    func close()
}

extension IOSHost: SimulatorHosting {}

/// The iOS host in the kept simulators: an `IOSHost` for each device class
/// a command asks, in that class's simulator, started when first asked, so
/// an iPhone variant draws on an iPhone's screen and an iPad variant on an
/// iPad's. A session stays in the simulator it was opened in. It answers
/// the commands the iOS host answers (docs/adr/0017-ios-host.md).
@MainActor
public final class SimulatorHosts: Hosting {
    public let platform = HostPlatform.iOS
    /// Starts the iOS host in the kept simulator of a device class.
    private let start: (String) throws -> any SimulatorHosting
    private var hosts: [String: any SimulatorHosting] = [:]
    /// The device class each open session was opened in.
    private var classes: [String: String] = [:]
    private var changed: (@MainActor (ReloadReport) -> Void)?

    /// Starts the iPhone's at once: its catalog is the prototype's.
    public init(_ start: @escaping (String) throws -> any SimulatorHosting) throws {
        self.start = start
        hosts["iPhone"] = try start("iPhone")
    }

    /// The iOS host every command without a session or variant goes to.
    private var first: any SimulatorHosting { hosts["iPhone"]! }
    public var catalog: Catalog { first.catalog }
    public var revision: String { first.revision }
    /// The runtime the iPhone's simulator reported at its launch.
    public var runtime: HostRuntime { first.runtime }

    /// The device class `command` draws in: its session's, `opened` the
    /// class of each open session, else its variant's, the iPhone's when
    /// it names none.
    static func deviceClass(of command: HostCommand, opened: [String: String], variants: [Variant]) -> String {
        if let session = command.session, let known = opened[session] { return known }
        let platform = command.store?.platform ?? command.variant.flatMap { id in variants.first { $0.id == id }?.platform }
        return platform == "iPad" ? "iPad" : "iPhone"
    }

    public func handle(_ command: HostCommand) -> HostReply {
        if command.command == .reload {
            let reports = hosts.keys.sorted().compactMap { hosts[$0]?.reload() }
            var merged = reports[0]
            merged.sessions = reports.flatMap(\.sessions)
            merged.error = reports.compactMap(\.error).first
            merged.buildSeconds = reports.map(\.buildSeconds).reduce(0, +)
            return HostReply(reload: merged)
        }
        let device = SimulatorHosts.deviceClass(of: command, opened: classes, variants: catalog.variants)
        let host: any SimulatorHosting
        do {
            host = try hosts[device] ?? started(device)
        } catch {
            var reply = HostReply(error: "\(error)")
            reply.id = command.id
            return reply
        }
        let reply = host.handle(command)
        if let session = command.session {
            if command.command == .close { classes[session] = nil } else if reply.error == nil { classes[session] = device }
        }
        return reply
    }

    private func started(_ device: String) throws -> any SimulatorHosting {
        let host = try start(device)
        hosts[device] = host
        if let changed { host.watch(changed) }
        return host
    }

    public func watch(_ changed: @escaping @MainActor (ReloadReport) -> Void) {
        self.changed = changed
        for host in hosts.values { host.watch(changed) }
    }

    /// Whether the last command's simulator app ended or hung and was
    /// launched again, and which: its sessions are gone with it.
    public func relaunched() throws -> Relaunch? {
        for (device, host) in hosts {
            guard let why = try host.relaunched() else { continue }
            classes = classes.filter { $0.value != device }
            return why
        }
        return nil
    }

    /// Ends each app; the simulators stay booted.
    public func close() {
        for host in hosts.values { host.close() }
        hosts = [:]
        classes = [:]
    }
}
#endif

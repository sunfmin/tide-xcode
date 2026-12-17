#if os(macOS)
import Foundation
import TideScene

/// An iOS simulator the iOS host's captures draw in: two per device class,
/// `tide-xcode iPhone`, `tide-xcode iPhone Duo`, `tide-xcode iPad` and a second of each, made once on the newest iOS
/// runtime installed and kept booted between runs, so a run only installs
/// and launches the iOS host's app in it. It runs while the Mac's session
/// is locked, where the iOS host's app on the Mac gets no window, and its
/// text grows with the text size (docs/adr/0017-ios-host.md).
public struct Simulator: Equatable, Sendable {
    public var udid: String
    /// The device class it stands for, as `Variant.platform` names it:
    /// `iPhone`, `iPhone Duo` or `iPad`.
    public var family: String

    public init(udid: String, family: String) {
        self.udid = udid
        self.family = family
    }

    /// What a run claims of it while it draws there (`Claims`).
    var claim: String { "simulator.\(udid)" }

    /// The name of the first kept simulator of `family`.
    public static func name(_ family: String) -> String { "tide-xcode \(family)" }

    /// The names of the kept simulators of `family`, in the order a run
    /// takes them: two draw at once in half the time of one after the
    /// other (docs/adr/0043-trimmed-simulators.md).
    static func names(_ family: String) -> [String] { [name(family), name(family) + "-2"] }

    /// The first kept simulator of `family` no other run holds, claimed for
    /// this process, made when there is none, booted when it is not, and
    /// trimmed. When others hold them all it waits, saying so. Never shut
    /// down.
    public static func kept(_ family: String) throws -> Simulator { try kept(family, claims: .shared) }

    static func kept(_ family: String, claims: Claims) throws -> Simulator {
        var known: [Simulator] = []
        let simulator = try hold(names(family).indices.map { number in
            {
                if number == known.count { known.append(try made(family, number)) }
                return known[number]
            }
        }, claims: claims)
        Mark(.boot, of: known.firstIndex(of: simulator).map { names(family)[$0] }).say()
        do {
            try simulator.boot()
            try simulator.trim()
        } catch {
            claims.release(simulator.claim)
            throw error
        }
        return simulator
    }

    /// The first of `candidates` no other process holds, claimed; each is
    /// asked for only when those before it are held. Waits for one when all
    /// are, saying so.
    static func hold(_ candidates: [() throws -> Simulator], claims: Claims) throws -> Simulator {
        _ = Claims.endOnExit
        var told = false
        while true {
            var owners: [String: Int32] = [:]
            var wanted = ""
            for candidate in candidates {
                let simulator = try candidate()
                wanted = name(simulator.family)
                guard case .held(let by) = claims.take([simulator.claim]) else { return simulator }
                owners.merge(by) { $1 }
            }
            if !told {
                FileHandle.standardError.write(Data("tide-host: every simulator this run draws in is held (\(claims.owners(owners))): waiting for one\n".utf8))
                Mark(.wait, of: "the simulator \(wanted) or its twin").say()
            }
            told = true
            usleep(500_000)
        }
    }

    /// The kept simulator of `family` at `number` of its `names`, made when
    /// there is none: the first of the newest runtime, the others as the
    /// first is, so a capture is the same drawn in any.
    private static func made(_ family: String, _ number: Int) throws -> Simulator {
        let (found, model) = try find(family, number, in: Data(try simctl(["list", "-j", "devices", "available"]).utf8))
        if let found { return found }
        guard let (runtime, type) = try model ?? newest(family, in: Data(try simctl(["list", "-j", "runtimes", "available"]).utf8)) else {
            throw HostError.refused("no iOS simulator runtime with an \(family) is installed: install one in Xcode › Settings › Components, or capture on the iOS host's app on the Mac (`--runtime mac`)")
        }
        let udid = try simctl(["create", names(family)[number], type, runtime]).trimmingCharacters(in: .whitespacesAndNewlines)
        return Simulator(udid: udid, family: family)
    }

    /// The kept simulator of `family` at `number` of its `names` that
    /// `simctl list -j devices` lists, and the model, runtime and device
    /// type, each is of: that of the first on the newest runtime that holds
    /// one. No model when there is no first.
    static func find(_ family: String, _ number: Int, in listed: Data) throws -> (Simulator?, model: (runtime: String, type: String)?) {
        struct Listed: Decodable {
            struct Device: Decodable { var name: String; var udid: String; var deviceTypeIdentifier: String }
            var devices: [String: [Device]]
        }
        let devices = try JSONDecoder().decode(Listed.self, from: listed).devices
        for runtime in devices.keys.sorted(by: { $0.compare($1, options: .numeric) == .orderedDescending }) {
            guard let there = devices[runtime], let first = there.first(where: { $0.name == name(family) }) else { continue }
            let found = there.first { $0.name == names(family)[number] && $0.deviceTypeIdentifier == first.deviceTypeIdentifier }
            return (found.map { Simulator(udid: $0.udid, family: family) }, (runtime, first.deviceTypeIdentifier))
        }
        return (nil, nil)
    }

    /// The newest iOS runtime `simctl list -j runtimes` lists, with the
    /// first device type of `family` it supports: what a kept simulator is
    /// made of. The iPhone Duo's product family is `iPhone` too, and it
    /// runs on a runtime of its own or a newer one: it is the `iPhone Duo`
    /// family's alone.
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
            let of = { (type: Listed.Runtime.DeviceType) in
                let duo = type.identifier.hasSuffix("iPhone-Duo")
                return family == "iPhone Duo" ? duo : type.productFamily == family && !duo
            }
            if let type = runtime.supportedDeviceTypes?.first(where: of) { return (runtime.identifier, type.identifier) }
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

    /// Turns the `unused` services off, and any other back on, and restarts
    /// it, when one is not so: the simulator keeps them so from then on. The run that calls
    /// it holds the simulator, so no other draws there. A service
    /// that will not go off costs memory alone, and the captures are drawn.
    func trim() throws {
        let off = { () throws -> Set<String> in
            let said = try Simulator.simctl(["spawn", udid, "launchctl", "print-disabled", "system"])
            return Set(said.split(separator: "\n").filter { $0.hasSuffix("=> disabled") }.compactMap { $0.split(separator: "\"").dropFirst().first.map(String.init) })
        }
        let before = try off()
        let changes = Simulator.unused.filter { !before.contains($0) }.map { ("disable", $0) }
            + before.subtracting(Simulator.unused).sorted().map { ("enable", $0) }
        guard !changes.isEmpty else { return }
        // `launchctl` takes one service a call: six calls at a time.
        DispatchQueue.concurrentPerform(iterations: 6) { lane in
            for at in stride(from: lane, to: changes.count, by: 6) {
                _ = try? Command.simulate(["spawn", udid, "launchctl", changes[at].0, "system/\(changes[at].1)"])
            }
        }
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
    /// ask again without end stays on, or its client is off too, and so
    /// does one a map is drawn by: which and why, and what to check before
    /// a label is added, docs/adr/0043-trimmed-simulators.md says.
    static let unused = """
        accessibility.axassetsd
        AccessibilityUIServer
        accountsd
        activityawardsd
        activitysharingd
        addressbooksyncd
        akd
        amsaccountsd
        amsengagementd
        amsondevicestoraged
        announced
        ap.adprivacyd
        ap.promotedcontentd
        appconduitd
        appleaccountd
        appleaccounttransparencyd
        appprotectiond
        appstorecomponentsd
        appstored
        apsd
        asktod
        aslmanager
        AssetCacheLocatorService
        assetsd
        assetsd.nebulad
        assetsubscriptiond
        assistant_cdmd
        assistant_service
        assistantd
        AuthenticationServicesCore.AuthenticationServicesAgent
        avatarsd
        biomed
        bird
        brook.brookcompaniond
        bulletindistributord
        businessservicesd
        calaccessd
        carkitd
        cdpd
        chronod
        ckdiscretionaryd
        cksharingmanagementd
        ClipServices.clipserviced
        cloudd
        cloudphotod
        cmfsyncagent
        communicationtrustd
        companionappd
        companiond
        contacts.postersyncd
        contactsd
        coredevice.dtdeviceinfod
        coreidvd
        corespeechd
        corespotlightservice
        countryd
        dasd
        dataaccess.dataaccessd
        deviceaccessd
        devicecheckd
        DeviceConfigurationAgent
        diagnosticextensionsd
        dmd
        donotdisturbd
        eligibilityd
        email.maild
        eventkitsyncd
        exchangesyncd
        facetimemessagestored
        familycircled
        FamilyControlsAgent
        featureaccessd
        feedbackd
        fileindexerd
        financed
        findmy.findmylocated
        finhealthd
        fitcore
        fitcore.session
        fitnesscoachingd
        fitnessintelligenced
        followupd
        GameController.gamecontrollerd
        gamed
        gamesaved
        generativeexperiencesd
        geoanalyticsd
        healthappd
        healthcontentd
        healthd
        healtheventsd
        healthrecordsd
        homed
        homeeventsd
        hybridsearchd
        icloudmailagent
        icloudsubscriptionoptimizerd
        identityservicesd
        ids_simd
        imautomatichistorydeletionagent
        ind
        intelligencecontextd
        intelligenceflowd
        intelligenceplatformd
        intelligencetasksd
        itunescloudd
        itunesstored
        jetpackassetd
        knowledgeconstructiond
        linkd
        liveactivitiesd
        localizationswitcherd
        locationd
        managedassetsd
        managedconfiguration.passcodenagd
        managedconfiguration.profiled
        ManagedSettingsAgent
        maps.destinationd
        Maps.geocorrectiond
        Maps.mapssyncd
        mediaanalysisd
        mediaanalysisd.service
        medialibraryd
        mediaremoted
        mediastream.mstreamd
        merchantd
        mlhostd
        mlruntimed
        mobileassetd
        mobiletimerd
        modelcatalogd
        modelmanagerd
        musicd
        nanoprefsyncd.2
        nanoregistrylaunchd
        nanotimekitcompaniond
        naturallanguaged
        navd
        newsd
        NPKCompanionAgent
        nsurlsessiond
        parsec-fbf
        parsecd
        passd
        peopled
        photoanalysisd
        photosface
        PosterBoard
        proactiveeventtrackerd
        protectedcloudstorage.protectedcloudkeysyncing
        purplebuddy.budd
        rapportd
        remindd
        RemoteManagementAgent
        remotemanagementd
        replicatord
        revisiond
        routined
        rtcreportingd
        Safari.History
        Safari.passwordbreachd
        Safari.SafeBrowsing.Service
        SafariBookmarksSyncAgent
        safarifetcherd
        ScreenTimeAgent
        ScreenTimeSettingsAgent
        searchd
        searchtoold
        SecureBackupDaemon
        securityuploadd
        sharingd
        siri.context.service
        siriactionsd
        siriinferenced
        siriknowledged
        sirittsd
        sociallayerd
        sosd
        spotlightknowledged
        spotlightknowledged.updater
        StatusKitAgent
        stickersd
        storagedatad
        storekitd
        suggestd
        swcd
        syncdefaultsd
        telephonyutilities.callservicesd
        textunderstandingd
        tipsd
        translationd
        triald
        tvremoted
        UsageTrackingAgent
        usernotificationsd
        videosubscriptionsd
        voicebankingd
        voiced
        wcd
        weatherd
        WebBookmarks.webbookmarksd
        webkit.adattributiond
        webkit.webpushd
        webprivacyd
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

    /// The device class started at once, its catalog the prototype's: every
    /// command that names no session or variant goes to it.
    private let firstClass: String

    /// Starts the iPad's at once where `targets`, the target platforms the
    /// project declares, name iPadOS and not iOS, else the iPhone's.
    public init(targets: Set<String>? = nil, _ start: @escaping (String) throws -> any SimulatorHosting) throws {
        self.start = start
        firstClass = targets.map { $0.contains("iPadOS") && !$0.contains("iOS") } == true ? "iPad" : "iPhone"
        hosts[firstClass] = try start(firstClass)
    }

    private var first: any SimulatorHosting { hosts[firstClass]! }
    public var catalog: Catalog { first.catalog }
    public var revision: String { first.revision }
    /// The runtime the first simulator reported at its launch.
    public var runtime: HostRuntime { first.runtime }

    /// The device class `command` draws in: its session's, `opened` the
    /// class of each open session, else its variant's, `first` when it
    /// names none or one no simulator draws, which that host refuses.
    static func deviceClass(of command: HostCommand, opened: [String: String], variants: [Variant], first: String) -> String {
        if let session = command.session, let known = opened[session] { return known }
        let platform = command.store?.platform ?? command.variant.flatMap { id in variants.first { $0.id == id }?.platform }
        return platform.flatMap { Variant.devices[$0]?.host == .iOS ? $0 : nil } ?? first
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
        let device = SimulatorHosts.deviceClass(of: command, opened: classes, variants: catalog.variants, first: firstClass)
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

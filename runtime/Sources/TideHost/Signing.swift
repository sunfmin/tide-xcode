#if os(macOS)
import CryptoKit
import Foundation

/// Signs the iOS host's app for development, so this Mac runs it: iOS runs
/// no app signed ad hoc or not at all. It signs with the host's own
/// credentials (the service `apple-dev-signing`) and a development profile
/// that is already on this Mac, and changes neither: the identity is
/// imported into a keychain made for each signing, outside the user's
/// search list, and deleted as soon as the signing ends.
public final class DevelopmentSigning {
    /// What the credentials are read from: the identity, as a base64 PKCS#12,
    /// its password, and the team.
    public static let variables = ["APPLE_DEV_P12_B64", "APPLE_DEV_P12_PASSWORD", "APPLE_DEV_TEAM"]

    /// Where Xcode and the device tools keep provisioning profiles.
    public static var profileDirectories: [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return ["Library/Developer/Xcode/UserData/Provisioning Profiles", "Library/MobileDevice/Provisioning Profiles"]
            .map { home.appendingPathComponent($0) }
    }

    let p12: Data
    let password: String
    public let team: String
    /// The identity's certificate, by its SHA-1, as `codesign` names it.
    public let identity: String
    /// The provisioning UDID of the Mac the app runs on.
    public let device: String
    private let profiles: [URL]
    private var found: [String: Profile] = [:]

    /// Reads the credentials from `environment`, and the identity from them,
    /// for an app to run on `device`, a provisioning UDID; refuses with the
    /// fix when they are missing, before `device` is read. `scratch` holds
    /// the keychain while the identity is read from it.
    public init(_ environment: [String: String], device: @autoclosure () throws -> String,
                profiles: [URL] = DevelopmentSigning.profileDirectories, scratch: URL) throws {
        let missing = DevelopmentSigning.variables.filter { (environment[$0] ?? "").isEmpty }
        guard missing.isEmpty, let p12 = Data(base64Encoded: environment["APPLE_DEV_P12_B64"]!, options: .ignoreUnknownCharacters) else {
            throw HostError.refused("""
                the iOS host runs only as an iOS app signed for development, and \(missing.isEmpty ? "APPLE_DEV_P12_B64 is not base64" : "\(missing.joined(separator: ", ")) \(missing.count == 1 ? "is" : "are") not set"): \
                run it with the host's signing credentials, `rolesmith env apple-dev-signing -- <command>` or `(eval "$(optokens env apple-dev-signing)"; <command>)`. \
                No other host stands in for iOS
                """)
        }
        self.p12 = p12
        password = environment["APPLE_DEV_P12_PASSWORD"]!
        team = environment["APPLE_DEV_TEAM"]!
        self.profiles = profiles
        identity = try DevelopmentSigning.withKeychain(p12, password, in: scratch) { keychain in
            let found = try DevelopmentSigning.run(["security", "find-identity", "-v", "-p", "codesigning", keychain.path])
            guard let hash = found.split(separator: "\n").lazy.compactMap({ line in
                line.split(separator: " ").first { $0.count == 40 && $0.allSatisfy(\.isHexDigit) }
            }).first else {
                throw HostError.refused("APPLE_DEV_P12_B64 holds no valid code-signing identity: \(found)")
            }
            return String(hash)
        }
        self.device = try device()
    }

    /// The profile that lets the identity run `bundleID` on the device, read
    /// once.
    public func profile(for bundleID: String) throws -> Profile {
        if let known = found[bundleID] { return known }
        let profile = try Profile.find(team: team, bundleID: bundleID, certificate: identity, device: device, in: profiles)
        found[bundleID] = profile
        return profile
    }

    /// The entitlements the app `bundleID` is signed with: its identifier,
    /// its team, and whether a debugger may attach, as its profile allows.
    public func entitlements(_ bundleID: String) throws -> [String: Any] {
        ["application-identifier": "\(team).\(bundleID)", "com.apple.developer.team-identifier": team,
         "get-task-allow": try profile(for: bundleID).getTaskAllow]
    }

    /// Signs the app `assemble` puts together (it builds), whose identifier
    /// is `bundleID`: each of its libraries first, then the app with its
    /// entitlements and its profile embedded. The keychain the signing
    /// takes is made on another thread while `assemble` runs, and deleted
    /// after, whether either fails. `scratch`, which must exist, holds the
    /// keychain and the entitlements. Answers the signed app.
    public func sign(bundleID: String, scratch: URL, _ assemble: () throws -> (app: URL, libraries: [URL])) throws -> URL {
        let profile = try profile(for: bundleID)
        let entitlements = scratch.appendingPathComponent("entitlements.plist")
        try PropertyListSerialization.data(fromPropertyList: try self.entitlements(bundleID), format: .xml, options: 0).write(to: entitlements)
        let (p12, password) = (p12, password)
        let (keychain, (app, libraries)) = try Beside.run({ try Keychain(p12, password, in: scratch) }, discard: { $0.delete() }, assemble)
        defer { keychain.delete() }
        try FileManager.default.copyItem(at: profile.path, to: app.appendingPathComponent("embedded.mobileprovision"))
        let sign = ["codesign", "--force", "--timestamp=none", "--sign", identity, "--keychain", keychain.path.path]
        for library in libraries { _ = try DevelopmentSigning.run(sign + [library.path]) }
        _ = try DevelopmentSigning.run(sign + ["--entitlements", entitlements.path, "--generate-entitlement-der", app.path])
        return app
    }

    /// Runs `body` with the identity `p12` in a keychain of its own,
    /// deleted after.
    private static func withKeychain<T>(_ p12: Data, _ password: String, in scratch: URL, _ body: (URL) throws -> T) throws -> T {
        let keychain = try Keychain(p12, password, in: scratch)
        defer { keychain.delete() }
        return try body(keychain.path)
    }

    /// The identity in a keychain made for one signing, outside the user's
    /// search list, unlocked with a password no one keeps.
    struct Keychain {
        let directory: URL
        var path: URL { directory.appendingPathComponent("run.keychain-db") }

        init(_ p12: Data, _ password: String, in scratch: URL) throws {
            directory = scratch.appendingPathComponent("signing-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            do { try fill(p12, password) } catch {
                delete()
                throw error
            }
        }

        private func fill(_ p12: Data, _ password: String) throws {
            let file = directory.appendingPathComponent("identity.p12")
            let secret = (0..<24).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined()
            try p12.write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
            _ = try DevelopmentSigning.run(["security", "create-keychain", "-p", secret, path.path])
            _ = try DevelopmentSigning.run(["security", "set-keychain-settings", path.path])
            _ = try DevelopmentSigning.run(["security", "unlock-keychain", "-p", secret, path.path])
            _ = try DevelopmentSigning.run(["security", "import", file.path, "-k", path.path, "-f", "pkcs12", "-P", password, "-T", "/usr/bin/codesign"])
            try? FileManager.default.removeItem(at: file)
            _ = try DevelopmentSigning.run(["security", "set-key-partition-list", "-S", "apple-tool:,apple:,codesign:", "-s", "-k", secret, path.path])
        }

        /// Deletes the keychain and its directory.
        func delete() {
            _ = try? Command.run(["security", "delete-keychain", path.path])
            try? FileManager.default.removeItem(at: directory)
        }
    }

    private static func run(_ arguments: [String]) throws -> String {
        let ran = try Command.run(arguments)
        guard ran.status == 0 else {
            // A password is never repeated in an error.
            let shown = arguments.enumerated().map { $0.offset > 0 && ["-p", "-P", "-k"].contains(arguments[$0.offset - 1]) ? "…" : $0.element }
            throw HostError.refused("`\(shown.prefix(3).joined(separator: " "))` failed: \(ran.output.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
        return ran.output
    }

    /// This Mac's provisioning UDID: what a development profile lists to
    /// let an iOS app run on it.
    public static func provisioningUDID() throws -> String {
        let read = try Command.run(["system_profiler", "SPHardwareDataType", "-json"])
        guard let json = try JSONSerialization.jsonObject(with: Data(read.output.utf8)) as? [String: Any],
              let hardware = (json["SPHardwareDataType"] as? [[String: Any]])?.first,
              let udid = hardware["provisioning_UDID"] as? String
        else { throw HostError.refused("this Mac reports no provisioning UDID: an iOS app runs only on a Mac with Apple silicon") }
        return udid
    }
}

/// Two pieces of work at once: `side` on another thread while `main` runs
/// on this one.
enum Beside {
    /// Answers what each made. When `main` fails, its failure is thrown
    /// once `side` is done, and what `side` made is given to `discard`;
    /// when only `side` fails, its failure is thrown once `main` is done.
    static func run<Side, Main>(_ side: @escaping () throws -> Side, discard: (Side) -> Void,
                                _ main: () throws -> Main) throws -> (side: Side, main: Main) {
        let slot = Slot<Side>()
        let done = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .userInitiated).async {
            slot.result = Result { try side() }
            done.signal()
        }
        let ran = Result { try main() }
        done.wait()
        switch (slot.result!, ran) {
        case let (.success(made), .success(main)): return (made, main)
        case let (.success(made), .failure(error)):
            discard(made)
            throw error
        case let (.failure(error), .success): throw error
        case let (.failure, .failure(error)): throw error
        }
    }
}

/// What a thread leaves for the one that waits for it.
private final class Slot<Value>: @unchecked Sendable {
    var result: Result<Value, Error>?
}

/// A development provisioning profile, as much of it as decides whether it
/// lets an identity run an app on a device.
public struct Profile: Equatable {
    public var path: URL
    public var name: String
    public var team: String
    /// `TEAM.bundle.id`, or a wildcard `TEAM.*`.
    public var applicationIdentifier: String
    public var expires: Date
    public var platforms: [String]
    public var devices: [String]
    public var allDevices: Bool
    /// The SHA-1 of each certificate it admits.
    public var certificates: [String]
    public var getTaskAllow: Bool

    /// The profile read from `plist`, a profile's decoded content.
    public init(_ plist: [String: Any], path: URL) {
        self.path = path
        name = plist["Name"] as? String ?? path.lastPathComponent
        team = (plist["TeamIdentifier"] as? [String])?.first ?? ""
        let entitlements = plist["Entitlements"] as? [String: Any] ?? [:]
        applicationIdentifier = entitlements["application-identifier"] as? String ?? ""
        getTaskAllow = entitlements["get-task-allow"] as? Bool ?? false
        expires = plist["ExpirationDate"] as? Date ?? .distantPast
        platforms = plist["Platform"] as? [String] ?? []
        devices = plist["ProvisionedDevices"] as? [String] ?? []
        allDevices = plist["ProvisionsAllDevices"] as? Bool ?? false
        certificates = (plist["DeveloperCertificates"] as? [Data] ?? []).map { der in
            Insecure.SHA1.hash(data: der).map { String(format: "%02X", $0) }.joined()
        }
    }

    /// Why this profile does not let `certificate` of `team` run `bundleID`
    /// on `device` at `now`; nil when it does.
    public func refusal(team: String, bundleID: String, certificate: String, device: String, now: Date = Date()) -> String? {
        if self.team != team { return "of team \(self.team)" }
        if !platforms.contains("iOS") { return "not for iOS" }
        if expires <= now { return "expired" }
        let prefix = applicationIdentifier.hasSuffix("*") ? String(applicationIdentifier.dropLast()) : nil
        guard applicationIdentifier == "\(team).\(bundleID)" || prefix.map({ "\(team).\(bundleID)".hasPrefix($0) }) == true else {
            return "for \(applicationIdentifier)"
        }
        if !allDevices, !devices.contains(device) { return "without this Mac" }
        if !certificates.contains(certificate.uppercased()) { return "without the certificate" }
        return nil
    }

    /// The profile in `directories` that lets `certificate` run `bundleID`
    /// on `device`: one for that identifier before a wildcard, then the one
    /// that expires last. Refused, naming why each profile is not it and
    /// the fix, when there is none.
    static func find(team: String, bundleID: String, certificate: String, device: String, in directories: [URL]) throws -> Profile {
        let files = directories.flatMap { directory in
            ((try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? [])
                .filter { $0.pathExtension == "mobileprovision" }
        }
        let profiles = files.sorted { $0.path < $1.path }.compactMap { file -> Profile? in
            guard let decoded = try? Command.run(["security", "cms", "-D", "-i", file.path]), decoded.status == 0,
                  let plist = try? PropertyListSerialization.propertyList(from: Data(decoded.output.utf8), format: nil) as? [String: Any]
            else { return nil }
            return Profile(plist, path: file)
        }
        return try pick(profiles, team: team, bundleID: bundleID, certificate: certificate, device: device, in: directories)
    }

    /// `find`'s choice among `profiles`, those read from `directories`.
    static func pick(_ profiles: [Profile], team: String, bundleID: String, certificate: String, device: String, in directories: [URL]) throws -> Profile {
        var refused: [String] = []
        var fitting: [Profile] = []
        for profile in profiles {
            if let why = profile.refusal(team: team, bundleID: bundleID, certificate: certificate, device: device) {
                refused.append("\(profile.name): \(why)")
            } else {
                fitting.append(profile)
            }
        }
        guard let best = fitting.max(by: { ($0.applicationIdentifier.hasSuffix("*") ? 0 : 1, $0.expires) < ($1.applicationIdentifier.hasSuffix("*") ? 0 : 1, $1.expires) }) else {
            throw HostError.refused("""
                no development profile lets team \(team)'s certificate \(certificate) run \(bundleID) on this Mac (provisioning UDID \(device)) \
                in \(directories.map(\.path).joined(separator: " or ")): \(refused.isEmpty ? "there are none" : refused.joined(separator: "; ")). \
                Register this Mac and make one for \(bundleID) or \(team).* with the App Store Connect key (apple-dev-signing's sign-for-development), then run again
                """)
        }
        return best
    }
}
#endif

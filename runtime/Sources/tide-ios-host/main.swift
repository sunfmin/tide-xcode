// The iOS host's app (docs/adr/0007-native-host.md): iOS's UIKit and
// SwiftUI, run on a Mac with Apple silicon as an iOS app, drawing a
// prototype's production views in a window per session. `IOSHost` on the
// Mac builds it with the prototype's library inside, signs it for
// development and launches it; it answers the host's commands on stdio.
import Foundation
import TideHost
import TideScene

#if os(iOS)
import UIKit

/// The keys of the app's Info.plist that name its prototype.
enum Key {
    /// The library's file name, in the app's Frameworks.
    static let library = "TideLibrary"
    /// The digest of the sources it was built from.
    static let revision = "TideRevision"
}

@MainActor
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

@MainActor
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene, SceneHost.windowScene == nil else { return }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        self.window = window
        do {
            try serve(scene)
        } catch {
            var reply = HostReply(error: "\(error)")
            reply.fault = error as? ModuleFault
            CommandLoop.emit(reply)
            exit(1)
        }
    }

    private func serve(_ scene: UIWindowScene) throws {
        // What the Mac names when the app writes nothing: the step it is in.
        CommandLoop.stage("turning on accessibility, a preference cfprefsd writes")
        SceneHost.windowScene = scene
        let info = Bundle.main.infoDictionary ?? [:]
        guard let name = info[Key.library] as? String, let revision = info[Key.revision] as? String else {
            throw HostError.load("the app's Info.plist names no \(Key.library) and \(Key.revision): IOSHost writes them")
        }
        let library = Bundle.main.privateFrameworksURL!.appendingPathComponent(name)
        CommandLoop.stage("loading \(name)")
        let host = try SceneHost(try LoadedModule(library, copy: nil), revision: revision)
        // On a device `devicectl` passes no input: each command comes as a file.
        var inbox: URL?
        if CommandLine.arguments.contains(CommandLoop.inboxArgument) {
            // The last run's command is not this one's.
            let file = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(CommandLoop.inboxPath)
            try? FileManager.default.removeItem(at: file)
            inbox = file
            // Auto-Lock counts from the last touch, and a locked device
            // suspends the app mid-run: it stays awake while it serves.
            UIApplication.shared.isIdleTimerDisabled = true
        }
        CommandLoop.stage("measuring the runtime")
        CommandLoop.emit(HostRuntime.current)
        var ready = HostReply(catalog: host.module.catalog)
        ready.catalogs = host.catalogs
        ready.revision = host.revision
        CommandLoop.emit(ready)
        let answer: @MainActor (HostCommand) -> HostReply = { command in
            var reply = host.handle(command)
            guard command.command == .open, reply.error == nil, let id = command.session,
                  let run = command.restore
            else { return reply }
            do {
                let outcome = try host.restore(id, run: run)
                let restored = host.handle(HostCommand(.inspect, session: id))
                reply.session = restored.session
                reply.reload = ReloadReport(revision: host.revision, buildSeconds: 0, loadMs: 0, sessions: [outcome])
            } catch {
                reply.error = "\(error)"
            }
            return reply
        }
        if let inbox { CommandLoop.start(inbox: inbox, answer) } else if let input { CommandLoop.start(input, answer) }
    }
}

/// The host's commands on this Mac, read from launch: the app ends at once
/// at their end, its host closed or gone however it ended, whatever its main
/// thread is doing, even before its scene connects. On 2026-12-14 apps hung
/// before serving outlived their killed hosts and held every identifier for
/// 40 min. A device's come in the inbox; a simulator's in the pipe
/// `CommandLoop.simulatorStdio` opens, as `simctl launch` passes no input.
let input = CommandLine.arguments.contains(CommandLoop.inboxArgument) ? nil : Lines(CommandLoop.simulatorStdio() ?? .standardInput) { _exit(0) }

UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(AppDelegate.self))
#else
FileHandle.standardError.write(Data("tide-ios-host is the iOS host's app, built for iOS: `tide-host serve --platform iOS` builds, signs and launches it\n".utf8))
exit(2)
#endif

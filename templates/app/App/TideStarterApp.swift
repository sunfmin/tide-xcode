import SwiftUI
import TideScene
import TideStarterApp

/// The app: the production screens on the run the app starts from. Until a
/// core flow's integration is approved, its dependencies are the fixtures;
/// a live service replaces them here, never in the views.
@main
struct TideStarterMain: App {
    @State private var store = Store(TideStarter.launch)

    var body: some Scene {
        WindowGroup {
            TideStarter.view(store.run.state) { store.send($0) }
        }
        #if os(macOS)
        .defaultSize(DesignTokens.Window.size)
        .commands { TideStarter.commands(store.run.state) { store.send($0) } }
        #endif
    }
}

/// Holds the app's run and moves its clock in real time: each action the
/// reducer schedules is applied when it falls due.
@MainActor
@Observable
final class Store {
    private(set) var run: Run<TideStarter>
    private var started = Date()

    init(_ run: Run<TideStarter>) {
        self.run = run
        send(.refresh)
    }

    func send(_ action: AppAction) {
        catchUp()
        run.send(action)
        if action == .openSettings { openSettings() }
        wake()
    }

    /// The app's own page in Settings; on the Mac, Privacy & Security.
    private func openSettings() {
        #if os(macOS)
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy")!)
        #else
        UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!)
        #endif
    }

    private func catchUp() {
        let elapsed = Int(Date().timeIntervalSince(started) * 1000)
        if elapsed > run.world.now { run.advance(elapsed - run.world.now) }
    }

    private func wake() {
        guard let due = run.world.pending.first?.due else { return }
        let wait = max(0, due - run.world.now)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(wait))
            catchUp()
            wake()
        }
    }
}

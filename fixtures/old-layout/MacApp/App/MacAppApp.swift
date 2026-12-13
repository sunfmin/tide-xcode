import SwiftUI
import TideScene
import MacAppApp

/// The app: the production screens on the run the app starts from. Until a
/// core flow's integration is approved, its dependencies are the fixtures;
/// a live service replaces them here, never in the views.
@main
struct MacAppMain: App {
    @State private var store = Store(MacApp.launch)

    var body: some Scene {
        WindowGroup {
            MacApp.view(store.run.state) { store.send($0) }
        }
    }
}

/// Holds the app's run and moves its clock in real time: each action the
/// reducer schedules is applied when it falls due.
@MainActor
@Observable
final class Store {
    private(set) var run: Run<MacApp>
    private var started = Date()

    init(_ run: Run<MacApp>) {
        self.run = run
        send(.refresh)
    }

    func send(_ action: AppAction) {
        catchUp()
        run.send(action)
        wake()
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

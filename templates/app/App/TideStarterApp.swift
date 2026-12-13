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
        .commands { ItemCommands(store: store) }
        #endif
    }
}

#if os(macOS)
/// The menu bar's commands: each the toolbar and the item offer, with its
/// shortcut, disabled where it does not apply rather than hidden.
struct ItemCommands: Commands {
    let store: Store

    private var opened: String? {
        guard case .detail(let id)? = store.run.state.path.last else { return nil }
        return id
    }

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Add Item") { store.send(.add) }
                .keyboardShortcut("n")
        }
        CommandGroup(replacing: .saveItem) {
            Button("Save") { store.send(.rename) }
                .keyboardShortcut("s")
                .disabled(opened == nil)
        }
        CommandMenu("Item") {
            Button("Mark as Done or Not Done") { if let id = opened { store.send(.toggle(id: id)) } }
                .keyboardShortcut("d", modifiers: [.command, .shift])
                .disabled(opened == nil)
        }
    }
}
#endif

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

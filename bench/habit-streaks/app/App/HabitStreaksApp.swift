import SwiftUI
import TideScene
import HabitStreaksApp

/// The app: the production screens on the run the app starts from.
@main
struct HabitStreaksMain: App {
    @State private var store = Store(HabitStreaks.launch)

    var body: some Scene {
        WindowGroup {
            HabitStreaks.view(store.run.state) { store.send($0) }
        }
        #if os(macOS)
        // The menu bar: what the toolbar and the habit offer, with their
        // shortcuts, disabled where they do not apply rather than hidden.
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Habit…") { store.send(.compose) }
                    .keyboardShortcut("n")
            }
            CommandMenu("Habit") {
                Button("Mark Done Today") { if let id = opened { store.send(.toggleToday(id: id)) } }
                    .keyboardShortcut("d", modifiers: [.command])
                    .disabled(opened == nil)
            }
        }
        #endif
    }

    private var opened: String? { store.run.state.opened?.id }
}

/// Holds the app's run and moves its clock in real time.
@MainActor
@Observable
final class Store {
    private(set) var run: Run<HabitStreaks>

    init(_ run: Run<HabitStreaks>) {
        self.run = run
    }

    func send(_ action: AppAction) {
        run.send(action)
    }
}

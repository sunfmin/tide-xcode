import Foundation
import SwiftUI
import TideScene

/// One item of the list.
public struct Item: Codable, Equatable, Identifiable, Sendable {
    /// Stable: the semantic ID of its row.
    public var id: String
    public var title: String
    public var done: Bool

    public init(_ id: String, _ title: String, done: Bool = false) {
        self.id = id
        self.title = title
        self.done = done
    }

    /// Whether its title is still to be typed: left so, it is no item.
    var isBlank: Bool { title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

/// What the list shows.
public enum ListPhase: Codable, Equatable, Sendable {
    case loading
    case loaded([Item])
    /// Why, as a key of the string catalog: the screen shows its translation.
    case failed(String)
    /// The user refused the app access to their items, or turned it off. The
    /// system's prompt does not come back: the way on is Settings.
    case denied

    /// Whether there is a list, empty or not, to add an item to.
    var isLoaded: Bool {
        if case .loaded = self { true } else { false }
    }
}

/// Where the user is: the list, then what they opened on top of it.
public enum Route: Codable, Equatable, Hashable, Sendable {
    case detail(String)
}

/// What loading the items answers: the service's result, or the user's
/// refusal of the system's access prompt, which the first load brings up.
public enum LoadOutcome: Codable, Equatable, Sendable {
    case items([Item])
    case failure(String)
    case denied
}

/// An item deleted, and its place in the list, where Undo puts it back.
public struct Deletion: Codable, Equatable, Sendable {
    public var item: Item
    public var index: Int
}

/// The whole app's state.
public struct AppState: Codable, Equatable {
    public var path: [Route]
    public var list: ListPhase
    /// What Undo takes back, the last one deleted first.
    public var deletions: [Deletion] = []
    /// Whether the list itself offers that Undo: from a deletion to the next
    /// thing done.
    public var offersUndo = false

    public init(path: [Route] = [], list: ListPhase) {
        self.path = path
        self.list = list
    }

    /// The deletion the list offers to take back.
    var undoable: Deletion? { offersUndo ? deletions.last : nil }

    public var items: [Item] {
        if case .loaded(let items) = list { return items }
        return []
    }
}

/// Everything a screen asks for.
public enum AppAction: Codable, Equatable {
    case refresh
    case loaded(outcome: LoadOutcome)
    /// Adds an untitled item and opens it, its title to be typed.
    case add
    case toggle(id: String)
    /// Takes the item from the list at once, opened or not: `undoDelete` puts
    /// the last one deleted back.
    case delete(id: String)
    case undoDelete
    /// The opened item's title, as typed: applied at once, with no Save.
    case editTitle(text: String)
    case open(id: String)
    case back
    /// Opens the app's page in Settings: the app's shell does (App/), so a
    /// prototype's session opens nothing.
    case openSettings
}

/// The app's dependencies, as fixtures: what each load answers in turn (the
/// last one again once the others are used), and how long it takes. A live
/// service replaces them only after the core flow's approval (docs: `tide-xcode help lifecycle`).
public struct AppFixtures: Codable, Equatable {
    public var loads: [LoadOutcome]
    /// How long the service takes, in milliseconds.
    public var latency: Int

    public init(loads: [LoadOutcome], latency: Int = 300) {
        self.loads = loads
        self.latency = latency
    }

    mutating func nextLoad() -> LoadOutcome {
        loads.count > 1 ? loads.removeFirst() : (loads.first ?? .items([]))
    }
}

/// The app as a prototype: its state, actions, fixtures and views, declared
/// once for the app, its previews, its tests and the native host.
public enum TideStarter: Prototype {
    public static let name = "TideStarter"

    // The denied list's words, keys of the string catalog: the system's app
    // is System Settings on the Mac, Settings on the iPhone and the iPad.
    #if os(macOS)
    static let denial = "The app can’t show your to-dos or save the ones you add without access to your items. Turn it on in System Settings."
    static let openSettings = "Open System Settings"
    #else
    static let denial = "The app can’t show your to-dos or save the ones you add without access to your items. Turn it on in Settings."
    static let openSettings = "Open Settings"
    #endif

    public static func screen(of state: AppState) -> String {
        switch state.path.last {
        case nil: return "list"
        case .detail?: return "detail"
        }
    }

    public static func reduce(_ state: inout AppState, _ action: AppAction, _ world: inout World<AppAction, AppFixtures>) {
        switch action {
        case .delete, .undoDelete, .loaded, .openSettings: break
        case .refresh, .add, .toggle, .editTitle, .open, .back: state.offersUndo = false
        }
        switch action {
        case .refresh:
            state.list = .loading
            state.deletions = []
            world.schedule(.loaded(outcome: world.fixtures.nextLoad()), after: world.fixtures.latency)
        case .loaded(outcome: .items(let items)):
            state.list = .loaded(items)
        case .loaded(outcome: .failure(let reason)):
            state.list = .failed(reason)
        case .loaded(outcome: .denied):
            state.list = .denied
        case .add:
            guard state.list.isLoaded else { return }
            leave(&state)
            let id = world.makeID("item")
            state.list = .loaded(state.items + [Item(id, "")])
            state.path.append(.detail(id))
        case .toggle(id: let id):
            state.list = .loaded(state.items.map { $0.id == id ? Item($0.id, $0.title, done: !$0.done) : $0 })
        case .delete(id: let id):
            guard let index = state.items.firstIndex(where: { $0.id == id }) else { return }
            if state.path.last == .detail(id) { state.path.removeLast() }
            var items = state.items
            let item = items.remove(at: index)
            state.list = .loaded(items)
            guard !item.isBlank else { return }
            state.deletions.append(Deletion(item: item, index: index))
            state.offersUndo = true
        case .undoDelete:
            guard let last = state.deletions.popLast() else { return }
            var items = state.items
            items.insert(last.item, at: min(last.index, items.count))
            state.list = .loaded(items)
        case .editTitle(text: let text):
            guard case .detail(let id)? = state.path.last else { return }
            state.list = .loaded(state.items.map { $0.id == id ? Item($0.id, text, done: $0.done) : $0 })
        case .open(id: let id):
            guard state.items.contains(where: { $0.id == id }) else { return }
            leave(&state)
            state.path.append(.detail(id))
        case .back:
            leave(&state)
        case .openSettings:
            break
        }
    }

    /// Closes the opened item. One left with a blank title is no item: it
    /// goes, as a list app drops a new row left empty.
    static func leave(_ state: inout AppState) {
        guard case .detail(let id)? = state.path.popLast() else { return }
        let blank = state.items.contains { $0.id == id && $0.isBlank }
        if blank { state.list = .loaded(state.items.filter { $0.id != id }) }
    }

    public static func semantics(of state: AppState) -> [SemanticItem] {
        switch state.path.last {
        case .detail(let id)?:
            guard let item = state.items.first(where: { $0.id == id }) else { return [] }
            return [
                SemanticItem(StarterID.detailTitle, role: "title", label: item.title),
                SemanticItem(StarterID.titleField, role: "field", label: "Title"),
                SemanticItem(StarterID.toggle, role: "button", label: item.done ? "Mark as not done" : "Mark as done"),
                SemanticItem(StarterID.delete, role: "button", label: "Delete Item"),
            ]
        case nil:
            var shown = [
                SemanticItem(StarterID.title, role: "title", label: "Items"),
                SemanticItem(StarterID.add, role: "button", label: "Add Item"),
            ]
            switch state.list {
            case .loading:
                shown.append(SemanticItem(StarterID.loading, role: "banner", label: "Loading your items…"))
            case .failed(let reason):
                shown.append(SemanticItem(StarterID.failure, role: "banner", label: reason))
                shown.append(SemanticItem(StarterID.retry, role: "button", label: "Try Again"))
            case .denied:
                shown.append(SemanticItem(StarterID.denied, role: "banner", label: "Access Is Off"))
                shown.append(SemanticItem(StarterID.openSettings, role: "button", label: openSettings))
            case .loaded(let items):
                if items.isEmpty {
                    shown.append(SemanticItem(StarterID.empty, role: "banner", label: "No Items Yet"))
                    shown.append(SemanticItem(StarterID.addFirst, role: "button", label: "Add Item"))
                }
                for item in items {
                    shown.append(SemanticItem(item.id, role: "row", label: item.title))
                    // The Mac ticks the selected row from its menus.
                    #if !os(macOS)
                    shown.append(SemanticItem(StarterID.check(item.id), role: "button", label: "Mark “\(item.title)” as \(item.done ? "not done" : "done")"))
                    #endif
                }
            }
            if state.undoable != nil {
                shown.append(SemanticItem(StarterID.deleted, role: "banner", label: "Item Deleted"))
                shown.append(SemanticItem(StarterID.undo, role: "button", label: "Undo"))
            }
            return shown
        }
    }

    @MainActor
    public static func view(_ state: AppState, send: @escaping (AppAction) -> Void) -> some View {
        AppRoot(state: state, send: send)
    }
}

/// The semantic IDs of the app's fixed items: the views and
/// `TideStarter.semantics` both read them from here.
public enum StarterID {
    public static let title = "items.title"
    public static let loading = "items.loading"
    public static let failure = "items.failure"
    public static let retry = "items.retry"
    public static let denied = "items.denied"
    public static let openSettings = "items.open-settings"
    public static let empty = "items.empty"
    public static let add = "items.add"
    /// An empty list's own Add Item, in its empty state.
    public static let addFirst = "items.add-first"
    /// The bar a deletion leaves under the list, and its Undo.
    public static let deleted = "items.deleted"
    public static let undo = "items.undo"
    /// The check in item `id`'s row, where it is a control of its own: on
    /// the iPhone and iPad.
    public static func check(_ id: String) -> String { "\(id).check" }
    public static let detailTitle = "detail.title"
    public static let titleField = "detail.title-field"
    public static let toggle = "detail.toggle"
    public static let delete = "detail.delete"
}

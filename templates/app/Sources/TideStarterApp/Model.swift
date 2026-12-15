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
}

/// What the list shows.
public enum ListPhase: Codable, Equatable, Sendable {
    case loading
    case loaded([Item])
    case failed(String)
    /// The user has not allowed the app to read their items.
    case denied
}

/// Where the user is: the list, then what they opened on top of it.
public enum Route: Codable, Equatable, Hashable, Sendable {
    case detail(String)
}

/// What loading the items answers: the service's result, or the user's
/// refusal or cancellation of the access prompt.
public enum LoadOutcome: Codable, Equatable, Sendable {
    case items([Item])
    case failure(String)
    case denied
}

/// The whole app's state.
public struct AppState: Codable, Equatable {
    public var path: [Route]
    public var list: ListPhase
    public var draft: String
    /// What the user has typed for the opened item's title.
    public var titleDraft: String
    /// The field whose button was pressed while it was blank: its screen
    /// says there what it lacks, as the button stays enabled at rest.
    public var missing: String?

    public init(path: [Route] = [], list: ListPhase, draft: String = "", titleDraft: String = "", missing: String? = nil) {
        self.path = path
        self.list = list
        self.draft = draft
        self.titleDraft = titleDraft
        self.missing = missing
    }

    public var items: [Item] {
        if case .loaded(let items) = list { return items }
        return []
    }
}

/// Everything a screen asks for.
public enum AppAction: Codable, Equatable {
    case refresh
    case loaded(outcome: LoadOutcome)
    case edit(text: String)
    case add
    case toggle(id: String)
    case editTitle(text: String)
    case rename
    case open(id: String)
    case back
    case requestAccess
    case accessAnswered(granted: Bool)
}

/// The app's dependencies, as fixtures: what each load answers in turn (the
/// last one again once the others are used), what the user answers when
/// asked for access, and how long each takes. A live service replaces them
/// only after the core flow's approval (docs: `tide-xcode help lifecycle`).
public struct AppFixtures: Codable, Equatable {
    public var loads: [LoadOutcome]
    public var grantsAccess: Bool
    /// How long the service and the prompt take, in milliseconds.
    public var latency: Int

    public init(loads: [LoadOutcome], grantsAccess: Bool = true, latency: Int = 300) {
        self.loads = loads
        self.grantsAccess = grantsAccess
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

    public static func screen(of state: AppState) -> String {
        switch state.path.last {
        case nil: return "list"
        case .detail?: return "detail"
        }
    }

    public static func reduce(_ state: inout AppState, _ action: AppAction, _ world: inout World<AppAction, AppFixtures>) {
        switch action {
        case .refresh:
            state.list = .loading
            world.schedule(.loaded(outcome: world.fixtures.nextLoad()), after: world.fixtures.latency)
        case .loaded(outcome: .items(let items)):
            state.list = .loaded(items)
        case .loaded(outcome: .failure(let reason)):
            state.list = .failed(reason)
        case .loaded(outcome: .denied):
            state.list = .denied
        case .edit(text: let text):
            state.draft = text
            state.missing = nil
        case .add:
            let title = state.draft.trimmingCharacters(in: .whitespacesAndNewlines)
            guard case .loaded(var items) = state.list else { return }
            guard !title.isEmpty else { return state.missing = StarterID.draft }
            items.append(Item(world.makeID("item"), title))
            state.list = .loaded(items)
            state.draft = ""
        case .toggle(id: let id):
            state.list = .loaded(state.items.map { $0.id == id ? Item($0.id, $0.title, done: !$0.done) : $0 })
        case .editTitle(text: let text):
            state.titleDraft = text
            state.missing = nil
        case .rename:
            let title = state.titleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
            guard case .detail(let id)? = state.path.last else { return }
            guard !title.isEmpty else { return state.missing = StarterID.titleField }
            state.list = .loaded(state.items.map { $0.id == id ? Item($0.id, title, done: $0.done) : $0 })
        case .open(id: let id):
            guard let item = state.items.first(where: { $0.id == id }) else { return }
            state.path.append(.detail(id))
            state.titleDraft = item.title
            state.missing = nil
        case .back:
            _ = state.path.popLast()
            state.missing = nil
        case .requestAccess:
            world.schedule(.accessAnswered(granted: world.fixtures.grantsAccess), after: world.fixtures.latency)
        case .accessAnswered(granted: let granted):
            if granted { reduce(&state, .refresh, &world) } else { state.list = .denied }
        }
    }

    public static func semantics(of state: AppState) -> [SemanticItem] {
        switch state.path.last {
        case .detail(let id)?:
            guard let item = state.items.first(where: { $0.id == id }) else { return [] }
            var shown = [
                SemanticItem(StarterID.detailTitle, role: "title", label: item.title),
                SemanticItem(StarterID.titleField, role: "field", label: "Title"),
            ]
            if state.missing == StarterID.titleField {
                shown.append(SemanticItem(StarterID.missing, role: "banner", label: "A title can’t be empty."))
            }
            return shown + [
                SemanticItem(StarterID.rename, role: "button", label: "Save"),
                SemanticItem(StarterID.toggle, role: "button", label: item.done ? "Mark as not done" : "Mark as done"),
            ]
        case nil:
            var shown = [SemanticItem(StarterID.title, role: "title", label: "Items")]
            switch state.list {
            case .loading:
                shown.append(SemanticItem(StarterID.loading, role: "banner", label: "Loading your items…"))
            case .failed(let reason):
                shown.append(SemanticItem(StarterID.failure, role: "banner", label: reason))
                shown.append(SemanticItem(StarterID.retry, role: "button", label: "Try Again"))
            case .denied:
                shown.append(SemanticItem(StarterID.denied, role: "banner", label: "Access needed"))
                shown.append(SemanticItem(StarterID.requestAccess, role: "button", label: "Allow Access"))
            case .loaded(let items):
                shown.append(SemanticItem(StarterID.draft, role: "field", label: "New item"))
                shown.append(SemanticItem(StarterID.add, role: "button", label: "Add"))
                if state.missing == StarterID.draft {
                    shown.append(SemanticItem(StarterID.missing, role: "banner", label: "Type a title first."))
                }
                if items.isEmpty { shown.append(SemanticItem(StarterID.empty, role: "banner", label: "No Items Yet")) }
                shown += items.map { SemanticItem($0.id, role: "row", label: $0.title) }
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
    public static let requestAccess = "items.request-access"
    public static let empty = "items.empty"
    public static let draft = "items.draft"
    public static let add = "items.add"
    /// An empty list's own Add Item, where its pane offers one.
    public static let addFirst = "items.add-first"
    public static let detailTitle = "detail.title"
    public static let titleField = "detail.title-field"
    public static let rename = "detail.rename"
    public static let toggle = "detail.toggle"
    /// What a blank field lacks, said beside it.
    public static let missing = "field.missing"
}

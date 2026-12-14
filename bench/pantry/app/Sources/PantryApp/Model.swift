import Foundation
import SwiftUI
import TideScene

/// Where an item is kept.
public enum Location: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case fridge, freezer, cupboard

    public var titleKey: LocalizedStringKey {
        switch self {
        case .fridge: return "Fridge"
        case .freezer: return "Freezer"
        case .cupboard: return "Cupboard"
        }
    }

    public var symbol: String {
        switch self {
        case .fridge: return "refrigerator"
        case .freezer: return "snowflake"
        case .cupboard: return "cabinet"
        }
    }
}

/// One food item in the pantry.
public struct Item: Codable, Equatable, Identifiable, Sendable {
    /// Stable: the semantic ID of its row.
    public var id: String
    public var name: String
    public var location: Location
    public var quantity: String
    /// The day it expires, as days after the app's reference day (`AppState.today`).
    public var expires: Int
    public var note: String

    public init(_ id: String, _ name: String, _ location: Location, quantity: String, expires: Int, note: String = "") {
        self.id = id
        self.name = name
        self.location = location
        self.quantity = quantity
        self.expires = expires
        self.note = note
    }
}

/// How soon an item expires, relative to today.
public enum Freshness: Equatable, Sendable {
    case expired(days: Int)
    case today
    case soon(days: Int)
    case fresh(days: Int)

    public init(daysLeft: Int) {
        if daysLeft < 0 { self = .expired(days: -daysLeft) }
        else if daysLeft == 0 { self = .today }
        else if daysLeft <= 2 { self = .soon(days: daysLeft) }
        else { self = .fresh(days: daysLeft) }
    }
}

/// What the list shows.
public enum ListPhase: Codable, Equatable, Sendable {
    case loading
    case loaded([Item])
    case failed(String)
    /// The user has not allowed the app to read their pantry.
    case denied
}

/// What the user opened beside the list.
public enum Route: Codable, Equatable, Hashable, Sendable {
    case detail(String)
    case add
}

/// What loading the pantry answers.
public enum LoadOutcome: Codable, Equatable, Sendable {
    case items([Item])
    case failure(String)
    case denied
}

/// The item being added.
public struct Draft: Codable, Equatable, Sendable {
    public var name: String
    public var location: Location
    public var quantity: String
    /// Days after today.
    public var expires: Int
    public var note: String

    public init(name: String = "", location: Location = .fridge, quantity: String = "", expires: Int = 7, note: String = "") {
        self.name = name
        self.location = location
        self.quantity = quantity
        self.expires = expires
        self.note = note
    }
}

/// The whole app's state.
public struct AppState: Codable, Equatable {
    public var path: [Route]
    public var list: ListPhase
    public var draft: Draft
    /// The field whose button was pressed while it was blank.
    public var missing: String?
    /// The reference day every expiry counts from: a fixed day in the
    /// fixtures, so captures never drift.
    public var today: Date
    /// The item last marked used up, until the user moves on: Undo puts it back.
    public var usedUp: Item?

    public init(path: [Route] = [], list: ListPhase, draft: Draft = Draft(), missing: String? = nil, today: Date = Pantry.referenceDay, usedUp: Item? = nil) {
        self.usedUp = usedUp
        self.path = path
        self.list = list
        self.draft = draft
        self.missing = missing
        self.today = today
    }

    public var items: [Item] {
        if case .loaded(let items) = list { return items }
        return []
    }

    /// The items kept in `location`, the soonest to expire first.
    public func items(in location: Location) -> [Item] {
        items.filter { $0.location == location }.sorted { ($0.expires, $0.name) < ($1.expires, $1.name) }
    }

    /// The items in the order the list shows them.
    public var shownItems: [Item] { Location.allCases.flatMap { items(in: $0) } }

    public func date(_ days: Int) -> Date {
        Calendar(identifier: .gregorian).date(byAdding: .day, value: days, to: today) ?? today
    }

    public func days(until date: Date) -> Int {
        let cal = Calendar(identifier: .gregorian)
        return cal.dateComponents([.day], from: cal.startOfDay(for: today), to: cal.startOfDay(for: date)).day ?? 0
    }
}

/// Everything a screen asks for.
public enum AppAction: Codable, Equatable {
    case refresh
    case loaded(outcome: LoadOutcome)
    case open(id: String)
    case back
    case startAdd
    case editName(String)
    case editLocation(Location)
    case editQuantity(String)
    case editExpiry(Int)
    case editNote(String)
    case saveNew
    case usedUp(id: String)
    case undoUsedUp
    case requestAccess
    case accessAnswered(granted: Bool)
}

/// The app's dependencies, as fixtures.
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

/// The app as a prototype.
public enum Pantry: Prototype {
    public static let name = "Pantry"

    /// The fixtures' today: 14 December 2026, noon UTC.
    public static let referenceDay = Date(timeIntervalSince1970: 1_797_249_600)

    public static func screen(of state: AppState) -> String {
        switch state.path.last {
        case nil: return "list"
        case .detail?: return "detail"
        case .add?: return "add"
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
        case .open(id: let id):
            guard state.items.contains(where: { $0.id == id }) else { return }
            state.path = [.detail(id)]
            state.usedUp = nil
            state.missing = nil
        case .back:
            _ = state.path.popLast()
            state.missing = nil
        case .startAdd:
            guard case .loaded = state.list else { return }
            state.path = [.add]
            state.usedUp = nil
            state.draft = Draft()
            state.missing = nil
        case .editName(let text):
            state.draft.name = text
            state.missing = nil
        case .editLocation(let location):
            state.draft.location = location
        case .editQuantity(let text):
            state.draft.quantity = text
        case .editExpiry(let days):
            state.draft.expires = days
        case .editNote(let text):
            state.draft.note = text
        case .saveNew:
            guard state.path.last == .add, case .loaded(var items) = state.list else { return }
            let name = state.draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return state.missing = PantryID.nameField }
            let id = world.makeID("item")
            let d = state.draft
            items.append(Item(id, name, d.location, quantity: d.quantity.trimmingCharacters(in: .whitespaces),
                              expires: d.expires, note: d.note.trimmingCharacters(in: .whitespacesAndNewlines)))
            state.list = .loaded(items)
            state.draft = Draft()
            state.path = [.detail(id)]
        case .usedUp(id: let id):
            guard let item = state.items.first(where: { $0.id == id }) else { return }
            state.list = .loaded(state.items.filter { $0.id != id })
            state.usedUp = item
            if state.path.last == .detail(id) { state.path = [] }
        case .undoUsedUp:
            guard let item = state.usedUp, case .loaded(var items) = state.list else { return }
            items.append(item)
            state.list = .loaded(items)
            state.usedUp = nil
            state.path = [.detail(item.id)]
        case .requestAccess:
            world.schedule(.accessAnswered(granted: world.fixtures.grantsAccess), after: world.fixtures.latency)
        case .accessAnswered(granted: let granted):
            if granted { reduce(&state, .refresh, &world) } else { state.list = .denied }
        }
    }

    public static func semantics(of state: AppState) -> [SemanticItem] {
        var shown: [SemanticItem] = []
        switch state.list {
        case .loading:
            shown.append(SemanticItem(PantryID.loading, role: "banner", label: "Loading your pantry…"))
        case .failed(let reason):
            shown.append(SemanticItem(PantryID.failure, role: "banner", label: reason))
            shown.append(SemanticItem(PantryID.retry, role: "button", label: "Try Again"))
        case .denied:
            shown.append(SemanticItem(PantryID.denied, role: "banner", label: "Access Needed"))
            shown.append(SemanticItem(PantryID.requestAccess, role: "button", label: "Allow Access"))
        case .loaded(let items):
            shown.append(SemanticItem(PantryID.add, role: "button", label: "Add Item"))
            if items.isEmpty {
                shown.append(SemanticItem(PantryID.empty, role: "banner", label: "Your Pantry Is Empty"))
                shown.append(SemanticItem(PantryID.addFirst, role: "button", label: "Add First Item"))
            }
            shown += state.shownItems.map { SemanticItem($0.id, role: "row", label: $0.name) }
        }
        switch state.path.last {
        case .detail(let id)?:
            if let item = state.items.first(where: { $0.id == id }) {
                shown.append(SemanticItem(PantryID.detailName, role: "title", label: item.name))
                shown.append(SemanticItem(PantryID.usedUp, role: "button", label: "Used Up"))
            }
        case .add?:
            shown.append(SemanticItem(PantryID.nameField, role: "field", label: "Name"))
            if state.missing == PantryID.nameField {
                shown.append(SemanticItem(PantryID.missing, role: "banner", label: "Give the item a name."))
            }
            shown.append(SemanticItem(PantryID.saveNew, role: "button", label: "Add to Pantry"))
        case nil:
            if let used = state.usedUp {
                shown.append(SemanticItem(PantryID.undo, role: "button", label: "Put It Back"))
            }
        }
        return shown
    }

    @MainActor
    public static func view(_ state: AppState, send: @escaping (AppAction) -> Void) -> some View {
        AppRoot(state: state, send: send)
    }
}

/// The semantic IDs of the app's fixed items.
public enum PantryID {
    public static let loading = "pantry.loading"
    public static let failure = "pantry.failure"
    public static let retry = "pantry.retry"
    public static let denied = "pantry.denied"
    public static let requestAccess = "pantry.request-access"
    public static let empty = "pantry.empty"
    public static let add = "pantry.add"
    public static let addFirst = "pantry.add-first"
    public static let undo = "pantry.undo"
    public static let detailName = "detail.name"
    public static let usedUp = "detail.used-up"
    public static let nameField = "add.name"
    public static let saveNew = "add.save"
    /// What a blank field lacks, said beside it.
    public static let missing = "field.missing"
}

import Foundation
import SwiftUI
import TideScene

/// One houseplant and when it was last watered.
public struct Plant: Codable, Equatable, Identifiable, Sendable {
    /// Stable: the semantic ID of its row.
    public var id: String
    public var name: String
    public var room: String
    /// Water every this many days.
    public var interval: Int
    /// The day it was last watered, as a day number (days since 2001-01-01).
    public var wateredDay: Int
    public var note: String

    public init(_ id: String, _ name: String, room: String, every interval: Int, wateredDay: Int, note: String = "") {
        self.id = id
        self.name = name
        self.room = room
        self.interval = interval
        self.wateredDay = wateredDay
        self.note = note
    }

    /// Days since it was watered, on `today`.
    public func daysSinceWatered(on today: Int) -> Int { max(0, today - wateredDay) }
    /// Days until it is due: 0 due today, negative overdue.
    public func daysUntilDue(on today: Int) -> Int { wateredDay + interval - today }
}

/// What the list shows.
public enum ListPhase: Codable, Equatable, Sendable {
    case loading
    case loaded([Plant])
    case failed(String)
}

/// Where the user is: the list, then what they opened on top of it.
public enum Route: Codable, Equatable, Hashable, Sendable {
    case detail(String)
}

/// What reading the saved plants answers.
public enum LoadOutcome: Codable, Equatable, Sendable {
    case plants([Plant])
    case failure(String)
}

/// The plant being added, as typed so far.
public struct PlantDraft: Codable, Equatable, Sendable {
    public var name: String
    public var room: String
    public var interval: Int
    public var note: String

    public init(name: String = "", room: String = "", interval: Int = 7, note: String = "") {
        self.name = name
        self.room = room
        self.interval = interval
        self.note = note
    }
}

/// The whole app's state.
public struct AppState: Codable, Equatable {
    public var path: [Route]
    public var list: ListPhase
    /// Today, as a day number: fixed in fixtures so every capture agrees.
    public var today: Int
    /// The add-plant sheet's draft while it is shown.
    public var adding: PlantDraft?
    /// The field whose button was pressed while it was blank.
    public var missing: String?

    public init(path: [Route] = [], list: ListPhase, today: Int, adding: PlantDraft? = nil, missing: String? = nil) {
        self.path = path
        self.list = list
        self.today = today
        self.adding = adding
        self.missing = missing
    }

    public var plants: [Plant] {
        if case .loaded(let plants) = list { return plants }
        return []
    }
}

/// Everything a screen asks for.
public enum AppAction: Codable, Equatable {
    case refresh
    case loaded(outcome: LoadOutcome)
    case open(id: String)
    case back
    case water(id: String)
    case setInterval(id: String, days: Int)
    case setNote(id: String, text: String)
    case startAdding
    case editDraft(PlantDraft)
    case cancelAdding
    case add
}

/// The app's dependencies, as fixtures: what each load answers in turn (the
/// last one again once the others are used) and how long each takes.
public struct AppFixtures: Codable, Equatable {
    public var loads: [LoadOutcome]
    /// How long reading the plants takes, in milliseconds.
    public var latency: Int

    public init(loads: [LoadOutcome], latency: Int = 300) {
        self.loads = loads
        self.latency = latency
    }

    mutating func nextLoad() -> LoadOutcome {
        loads.count > 1 ? loads.removeFirst() : (loads.first ?? .plants([]))
    }
}

/// The app as a prototype: its state, actions, fixtures and views, declared
/// once for the app, its previews, its tests and the native host.
public enum PlantCare: Prototype {
    public static let name = "PlantCare"

    public static func screen(of state: AppState) -> String {
        if state.adding != nil { return "add" }
        switch state.path.last {
        case nil: return "list"
        case .detail?: return "detail"
        }
    }

    private static func update(_ state: inout AppState, _ id: String, _ change: (inout Plant) -> Void) {
        state.list = .loaded(state.plants.map { plant in
            var plant = plant
            if plant.id == id { change(&plant) }
            return plant
        })
    }

    public static func reduce(_ state: inout AppState, _ action: AppAction, _ world: inout World<AppAction, AppFixtures>) {
        switch action {
        case .refresh:
            state.list = .loading
            world.schedule(.loaded(outcome: world.fixtures.nextLoad()), after: world.fixtures.latency)
        case .loaded(outcome: .plants(let plants)):
            state.list = .loaded(plants)
        case .loaded(outcome: .failure(let reason)):
            state.list = .failed(reason)
        case .open(id: let id):
            guard state.plants.contains(where: { $0.id == id }) else { return }
            state.path = [.detail(id)]
        case .back:
            _ = state.path.popLast()
        case .water(id: let id):
            let today = state.today
            update(&state, id) { $0.wateredDay = today }
        case .setInterval(id: let id, days: let days):
            update(&state, id) { $0.interval = min(60, max(1, days)) }
        case .setNote(id: let id, text: let text):
            update(&state, id) { $0.note = text }
        case .startAdding:
            state.adding = PlantDraft()
            state.missing = nil
        case .editDraft(let draft):
            state.adding = draft
            state.missing = nil
        case .cancelAdding:
            state.adding = nil
            state.missing = nil
        case .add:
            guard let draft = state.adding, case .loaded(var plants) = state.list else { return }
            let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return state.missing = PlantID.nameField }
            let room = draft.room.trimmingCharacters(in: .whitespacesAndNewlines)
            plants.append(Plant(world.makeID("plant"), name, room: room, every: draft.interval,
                                wateredDay: state.today, note: draft.note))
            state.list = .loaded(plants)
            state.adding = nil
        }
    }

    public static func semantics(of state: AppState) -> [SemanticItem] {
        if let draft = state.adding {
            var shown = [
                SemanticItem(PlantID.addTitle, role: "title", label: "New Plant"),
                SemanticItem(PlantID.nameField, role: "field", label: "Name"),
                SemanticItem(PlantID.roomField, role: "field", label: "Room"),
                SemanticItem(PlantID.intervalStepper, role: "stepper", label: "Water every \(draft.interval) days"),
                SemanticItem(PlantID.noteField, role: "field", label: "Note"),
                SemanticItem(PlantID.cancel, role: "button", label: "Cancel"),
                SemanticItem(PlantID.confirmAdd, role: "button", label: "Add"),
            ]
            if state.missing == PlantID.nameField {
                shown.append(SemanticItem(PlantID.missing, role: "banner", label: "Give the plant a name."))
            }
            return shown
        }
        switch state.path.last {
        case .detail(let id)?:
            guard let plant = state.plants.first(where: { $0.id == id }) else { return [] }
            return [
                SemanticItem(PlantID.detailTitle, role: "title", label: plant.name),
                SemanticItem(PlantID.status, role: "text", label: "status"),
                SemanticItem(PlantID.intervalStepper, role: "stepper", label: "Water every \(plant.interval) days"),
                SemanticItem(PlantID.noteField, role: "field", label: "Note"),
                SemanticItem(PlantID.water, role: "button", label: "Watered Today"),
            ]
        case nil:
            var shown = [SemanticItem(PlantID.title, role: "title", label: "Plants")]
            switch state.list {
            case .loading:
                shown.append(SemanticItem(PlantID.loading, role: "banner", label: "Loading your plants…"))
            case .failed(let reason):
                shown.append(SemanticItem(PlantID.failure, role: "banner", label: reason))
                shown.append(SemanticItem(PlantID.retry, role: "button", label: "Try Again"))
            case .loaded(let plants):
                shown.append(SemanticItem(PlantID.add, role: "button", label: "Add Plant"))
                if plants.isEmpty { shown.append(SemanticItem(PlantID.empty, role: "banner", label: "No Plants Yet")) }
                shown += plants.map { SemanticItem($0.id, role: "row", label: $0.name) }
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
/// `PlantCare.semantics` both read them from here.
public enum PlantID {
    public static let title = "plants.title"
    public static let loading = "plants.loading"
    public static let failure = "plants.failure"
    public static let retry = "plants.retry"
    public static let empty = "plants.empty"
    public static let add = "plants.add"
    public static let detailTitle = "detail.title"
    public static let status = "detail.status"
    public static let intervalStepper = "plant.interval"
    public static let noteField = "plant.note"
    public static let water = "detail.water"
    public static let addTitle = "add.title"
    public static let nameField = "add.name"
    public static let roomField = "add.room"
    public static let cancel = "add.cancel"
    public static let confirmAdd = "add.confirm"
    /// What a blank field lacks, said beside it.
    public static let missing = "field.missing"
}

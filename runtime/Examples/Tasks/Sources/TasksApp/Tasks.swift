import Foundation
import SwiftUI
import TideScene

/// One task.
public struct TaskItem: Codable, Equatable, Identifiable, Sendable {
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
    case loaded([TaskItem])
    case failed(String)
    /// The user has not allowed the app to read their tasks.
    case denied
}

/// Where the user is: the list, then what they opened on top of it.
public enum Route: Codable, Equatable, Hashable, Sendable {
    case detail(String)
    case settings
}

/// What a sheet presents over the screens.
public enum Sheet: String, Codable, Equatable, Sendable {
    /// A new task: the day it is due, in the locale's words.
    case compose
}

/// What loading the tasks answers.
public enum LoadOutcome: Codable, Equatable, Sendable {
    case items([TaskItem])
    case failure(String)
    case denied
}

/// The whole app's state.
public struct TasksState: Codable, Equatable {
    public var path: [Route]
    public var list: ListPhase
    public var draft: String
    /// Whether the list sits beside a sidebar of lists, a split view.
    public var sidebar: Bool
    /// Whether the tasks are that sidebar's rows, the selected one opened
    /// beside them.
    public var selects: Bool
    /// What a sheet presents over the screens, if anything.
    public var sheet: Sheet?

    public init(path: [Route] = [], list: ListPhase, draft: String = "", sidebar: Bool = false, selects: Bool = false, sheet: Sheet? = nil) {
        self.path = path
        self.list = list
        self.draft = draft
        self.sidebar = sidebar
        self.selects = selects
        self.sheet = sheet
    }

    var items: [TaskItem] {
        if case .loaded(let items) = list { return items }
        return []
    }
}

/// Everything a screen asks for.
public enum TasksAction: Codable, Equatable {
    case refresh
    case loaded(outcome: LoadOutcome)
    case edit(text: String)
    case add
    case toggle(id: String)
    case delete(id: String)
    case open(id: String)
    case openSettings
    /// Closes the sheet.
    case dismiss
    case back
    case requestAccess
    case accessAnswered(granted: Bool)
}

/// The tasks service and the permission prompt, as fixtures: what each load
/// answers in turn (the last one again once the others are used) and what
/// the user answers when asked for access.
public struct TasksFixtures: Codable, Equatable {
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

/// The task list prototype.
public enum Tasks: Prototype {
    public static let name = "Tasks"

    public static func screen(of state: TasksState) -> String {
        switch state.path.last {
        case nil: return "list"
        case .detail?: return "detail"
        case .settings?: return "settings"
        }
    }

    public static func reduce(_ state: inout TasksState, _ action: TasksAction, _ world: inout World<TasksAction, TasksFixtures>) {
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
        case .add:
            let title = state.draft.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty, case .loaded(var items) = state.list else { return }
            items.append(TaskItem(world.makeID("task"), title))
            state.list = .loaded(items)
            state.draft = ""
        case .toggle(id: let id):
            state.list = .loaded(state.items.map { $0.id == id ? TaskItem($0.id, $0.title, done: !$0.done) : $0 })
        case .delete(id: let id):
            state.list = .loaded(state.items.filter { $0.id != id })
            state.path.removeAll { $0 == .detail(id) }
        case .open(id: let id):
            guard state.items.contains(where: { $0.id == id }) else { return }
            if state.selects { state.path = [] }
            state.path.append(.detail(id))
        case .openSettings:
            state.path.append(.settings)
        case .dismiss:
            state.sheet = nil
        case .back:
            _ = state.path.popLast()
        case .requestAccess:
            world.schedule(.accessAnswered(granted: world.fixtures.grantsAccess), after: world.fixtures.latency)
        case .accessAnswered(granted: let granted):
            if granted { reduce(&state, .refresh, &world) }
        }
    }

    public static func semantics(of state: TasksState) -> [SemanticItem] {
        switch state.path.last {
        case .detail(let id)?:
            guard let item = state.items.first(where: { $0.id == id }) else { return [] }
            return (state.selects ? state.items.map { SemanticItem($0.id, role: "row", label: $0.title) } : []) + [
                SemanticItem(TasksID.detailTitle, role: "title", label: item.title),
                SemanticItem(TasksID.toggle, role: "button", label: item.done ? "Mark as not done" : "Mark as done"),
                SemanticItem(TasksID.delete, role: "button", label: "Delete"),
            ]
        case .settings?:
            return [SemanticItem(TasksID.settingsTitle, role: "title", label: "Settings")]
        case nil:
            var shown = [SemanticItem(TasksID.title, role: "title", label: "Tasks")]
            switch state.list {
            case .loading:
                shown.append(SemanticItem(TasksID.loading, role: "banner", label: "Loading tasks"))
            case .failed(let reason):
                shown.append(SemanticItem(TasksID.failure, role: "banner", label: reason))
                shown.append(SemanticItem(TasksID.retry, role: "button", label: "Try Again"))
            case .denied:
                shown.append(SemanticItem(TasksID.denied, role: "banner", label: "Tasks needs access"))
                shown.append(SemanticItem(TasksID.requestAccess, role: "button", label: "Allow Access"))
            case .loaded(let items):
                shown.append(SemanticItem(TasksID.draft, role: "field", label: "New task"))
                shown.append(SemanticItem(TasksID.add, role: "button", label: "Add"))
                if items.isEmpty { shown.append(SemanticItem(TasksID.empty, role: "banner", label: "No tasks yet")) }
                shown += items.map { SemanticItem($0.id, role: "row", label: $0.title) }
                if state.sheet == .compose { shown.append(SemanticItem(TasksID.due, role: "text", label: "Due")) }
            }
            return shown
        }
    }

    @MainActor
    public static func view(_ state: TasksState, send: @escaping (TasksAction) -> Void) -> some View {
        TasksRoot(state: state, send: send)
    }
}

/// The semantic IDs of the prototype's fixed items: the views and
/// `Tasks.semantics` both read them from here.
public enum TasksID {
    public static let title = "tasks.title"
    public static let loading = "tasks.loading"
    public static let failure = "tasks.failure"
    public static let retry = "tasks.retry"
    public static let denied = "tasks.denied"
    public static let requestAccess = "tasks.request-access"
    public static let empty = "tasks.empty"
    public static let draft = "tasks.draft"
    public static let add = "tasks.add"
    public static let detailTitle = "detail.title"
    public static let toggle = "detail.toggle"
    public static let delete = "detail.delete"
    public static let settingsTitle = "settings.title"
    public static let due = "compose.due"
}

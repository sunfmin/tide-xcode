import Foundation
import SwiftUI
import TideScene

/// A colour of the habit palette: each habit wears one.
public enum HabitColor: String, Codable, CaseIterable, Sendable {
    case coral, amber, green, teal, blue, indigo, pink

    public var color: Color {
        switch self {
        case .coral: return Color(red: 0.93, green: 0.36, blue: 0.29)
        case .amber: return Color(red: 0.95, green: 0.62, blue: 0.13)
        case .green: return Color(red: 0.24, green: 0.68, blue: 0.36)
        case .teal: return Color(red: 0.11, green: 0.62, blue: 0.64)
        case .blue: return Color(red: 0.16, green: 0.45, blue: 0.86)
        case .indigo: return Color(red: 0.38, green: 0.33, blue: 0.83)
        case .pink: return Color(red: 0.86, green: 0.30, blue: 0.56)
        }
    }
}

/// The symbols a new habit picks from.
public enum HabitSymbols {
    public static let all = [
        "figure.walk", "book.fill", "drop.fill", "moon.zzz.fill",
        "leaf.fill", "dumbbell.fill", "pencil", "heart.fill",
    ]

    /// What VoiceOver reads for each: the catalog's keys.
    public static let names = [
        "figure.walk": "Walking", "book.fill": "Reading", "drop.fill": "Water", "moon.zzz.fill": "Sleep",
        "leaf.fill": "Nature", "dumbbell.fill": "Exercise", "pencil": "Writing", "heart.fill": "Health",
    ]
}

/// One habit: what it is, how it looks, how often it is meant, and the days
/// it was done, each as days before today (0 is today).
public struct Habit: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var symbol: String
    public var color: HabitColor
    /// Days a week it is meant, 1 to 7.
    public var target: Int
    public var done: Set<Int>

    public init(_ id: String, _ name: String, symbol: String, color: HabitColor, target: Int = 7, done: Set<Int> = []) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.color = color
        self.target = target
        self.done = done
    }

    public var doneToday: Bool { done.contains(0) }

    /// Days in a row up to today; today not done yet does not break it.
    public var currentStreak: Int {
        var day = doneToday ? 0 : 1
        var count = 0
        while done.contains(day) { count += 1; day += 1 }
        return count
    }

    /// The longest run of days in a row ever done.
    public var bestStreak: Int {
        var best = 0
        for day in done where !done.contains(day - 1) {
            var length = 0
            while done.contains(day + length) { length += 1 }
            best = max(best, length)
        }
        return best
    }

    /// Of the days meant in the last eight weeks, how many were done, 0...100.
    public var completion: Int {
        let meant = target * 8
        let doneIn = done.filter { $0 < 56 }.count
        return meant == 0 ? 0 : min(100, Int((Double(doneIn) / Double(meant) * 100).rounded()))
    }
}

/// What the new-habit form holds while it is open.
public struct Draft: Codable, Equatable, Sendable {
    public var name: String
    public var symbol: String
    public var color: HabitColor
    public var target: Int

    public init(name: String = "", symbol: String = HabitSymbols.all[0], color: HabitColor = .teal, target: Int = 5) {
        self.name = name
        self.symbol = symbol
        self.color = color
        self.target = target
    }
}

/// Where the user is: the list, then the habit opened on top of it.
public enum Route: Codable, Equatable, Hashable, Sendable {
    case detail(String)
}

/// The whole app's state.
public struct AppState: Codable, Equatable {
    public var path: [Route]
    public var habits: [Habit]
    /// The new-habit form, presented over the list while it is not nil.
    public var draft: Draft?
    /// The field whose confirm was pressed while it was blank.
    public var missing: String?

    public init(path: [Route] = [], habits: [Habit], draft: Draft? = nil, missing: String? = nil) {
        self.path = path
        self.habits = habits
        self.draft = draft
        self.missing = missing
    }

    public var opened: Habit? {
        guard case .detail(let id)? = path.last else { return nil }
        return habits.first { $0.id == id }
    }
}

/// Everything a screen asks for.
public enum AppAction: Codable, Equatable {
    case toggleToday(id: String)
    case open(id: String)
    case back
    case compose
    case cancel
    case editName(text: String)
    case pickSymbol(String)
    case pickColor(HabitColor)
    case setTarget(Int)
    case save
}

/// The app has no service: its habits are its own. The fixtures are only
/// what it starts with.
public struct AppFixtures: Codable, Equatable {
    public var habits: [Habit]

    public init(habits: [Habit]) {
        self.habits = habits
    }
}

/// The app as a prototype: its state, actions, fixtures and views, declared
/// once for the app, its previews, its tests and the native host.
public enum HabitStreaks: Prototype {
    public static let name = "HabitStreaks"

    public static func screen(of state: AppState) -> String {
        if state.draft != nil { return "new-habit" }
        switch state.path.last {
        case nil: return "list"
        case .detail?: return "detail"
        }
    }

    public static func reduce(_ state: inout AppState, _ action: AppAction, _ world: inout World<AppAction, AppFixtures>) {
        switch action {
        case .toggleToday(id: let id):
            state.habits = state.habits.map { habit in
                guard habit.id == id else { return habit }
                var changed = habit
                if changed.done.contains(0) { changed.done.remove(0) } else { changed.done.insert(0) }
                return changed
            }
        case .open(id: let id):
            guard state.habits.contains(where: { $0.id == id }) else { return }
            state.path = [.detail(id)]
        case .back:
            _ = state.path.popLast()
        case .compose:
            state.draft = Draft()
            state.missing = nil
        case .cancel:
            state.draft = nil
            state.missing = nil
        case .editName(text: let text):
            state.draft?.name = text
            state.missing = nil
        case .pickSymbol(let symbol):
            state.draft?.symbol = symbol
        case .pickColor(let color):
            state.draft?.color = color
        case .setTarget(let target):
            state.draft?.target = min(7, max(1, target))
        case .save:
            guard let draft = state.draft else { return }
            let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return state.missing = HabitID.nameField }
            state.habits.append(Habit(world.makeID("habit"), name, symbol: draft.symbol, color: draft.color, target: draft.target))
            state.draft = nil
            state.missing = nil
        }
    }

    public static func semantics(of state: AppState) -> [SemanticItem] {
        if let draft = state.draft {
            var shown = [
                SemanticItem(HabitID.formTitle, role: "title", label: "New Habit"),
                SemanticItem(HabitID.nameField, role: "field", label: "Name"),
            ]
            if state.missing == HabitID.nameField {
                shown.append(SemanticItem(HabitID.missing, role: "banner", label: "Give the habit a name."))
            }
            shown += HabitSymbols.all.map { SemanticItem(HabitID.symbol($0), role: "option", label: $0) }
            shown += HabitColor.allCases.map { SemanticItem(HabitID.color($0), role: "option", label: $0.rawValue) }
            shown.append(SemanticItem(HabitID.target, role: "field", label: "\(draft.target)"))
            shown.append(SemanticItem(HabitID.cancel, role: "button", label: "Cancel"))
            shown.append(SemanticItem(HabitID.save, role: "button", label: "Add"))
            return shown
        }
        if let habit = state.opened {
            return [
                SemanticItem(HabitID.detailTitle, role: "title", label: habit.name),
                SemanticItem(HabitID.current, role: "stat", label: "\(habit.currentStreak)"),
                SemanticItem(HabitID.best, role: "stat", label: "\(habit.bestStreak)"),
                SemanticItem(HabitID.completion, role: "stat", label: "\(habit.completion)"),
                SemanticItem(HabitID.grid, role: "grid", label: "Last 8 weeks"),
                SemanticItem(HabitID.toggle, role: "button", label: habit.doneToday ? "Done today" : "Mark done today"),
            ]
        }
        var shown = [
            SemanticItem(HabitID.title, role: "title", label: "Habits"),
            SemanticItem(HabitID.compose, role: "button", label: "New Habit"),
        ]
        if state.habits.isEmpty { shown.append(SemanticItem(HabitID.empty, role: "banner", label: "No Habits Yet")) }
        shown += state.habits.map { SemanticItem($0.id, role: "row", label: $0.name) }
        return shown
    }

    @MainActor
    public static func view(_ state: AppState, send: @escaping (AppAction) -> Void) -> some View {
        AppRoot(state: state, send: send)
    }
}

/// The semantic IDs of the app's fixed items: the views and
/// `HabitStreaks.semantics` both read them from here.
public enum HabitID {
    public static let title = "habits.title"
    public static let empty = "habits.empty"
    public static let compose = "habits.compose"
    public static let detailTitle = "detail.title"
    public static let current = "detail.current"
    public static let best = "detail.best"
    public static let completion = "detail.completion"
    public static let grid = "detail.grid"
    public static let toggle = "detail.toggle"
    public static let formTitle = "form.title"
    public static let nameField = "form.name"
    public static let target = "form.target"
    public static let cancel = "form.cancel"
    public static let save = "form.save"
    public static func symbol(_ name: String) -> String { "form.symbol.\(name)" }
    public static func color(_ color: HabitColor) -> String { "form.color.\(color.rawValue)" }
    public static func check(_ id: String) -> String { "\(id).check" }
    /// What a blank field lacks, said beside it.
    public static let missing = "field.missing"
}

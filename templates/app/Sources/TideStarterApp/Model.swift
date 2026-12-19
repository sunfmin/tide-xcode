import Foundation
import SwiftUI
import TideScene

/// One item of the list: its title, what its row shows, and its note, what
/// only the opened item shows.
public struct Item: Codable, Equatable, Identifiable, Sendable {
    /// Stable: the semantic ID of its row.
    public var id: String
    public var title: String
    public var note: String
    public var done: Bool

    public init(_ id: String, _ title: String, note: String = "", done: Bool = false) {
        self.id = id
        self.title = title
        self.note = note
        self.done = done
    }
}

/// What the editor holds, as typed: an item's title and note before Add or
/// Save applies them, and Cancel drops them.
public struct Draft: Codable, Equatable, Sendable {
    /// The item it edits; nil for one still to be added.
    public var id: String?
    public var title: String
    public var note: String
    /// Whether Add or Save was pressed with no title: the editor says so.
    public var untitled = false

    public init(id: String? = nil, title: String = "", note: String = "") {
        self.id = id
        self.title = title
        self.note = note
    }

    /// Its title is still to be typed, or was cleared.
    var isBlank: Bool { title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

/// What the list shows.
public enum ListPhase: Codable, Equatable, Sendable {
    case loading
    case loaded([Item])
    /// Why, as a key of the string catalog: the screen shows its translation.
    case failed(String)

    /// Whether there is a list, empty or not, to add an item to.
    var isLoaded: Bool {
        if case .loaded = self { true } else { false }
    }
}

/// Where the user is: the list, then what they opened on top of it.
public enum Route: Codable, Equatable, Hashable, Sendable {
    case detail(String)
}

/// What loading the items answers: the service's result. The items are
/// the app's own, which no permission guards; an app that reads what the
/// system guards gives that screen its denied state (`tide-xcode help design`).
public enum LoadOutcome: Codable, Equatable, Sendable {
    case items([Item])
    case failure(String)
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
    /// The editor, a sheet over what is shown: an item to add, or the opened
    /// one's title and note.
    public var editor: Draft?

    public init(path: [Route] = [], list: ListPhase, editor: Draft? = nil) {
        self.path = path
        self.list = list
        self.editor = editor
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
    /// Opens the editor on an item still to be added, its title to be typed.
    case add
    /// Opens the editor on the opened item.
    case edit
    case toggle(id: String)
    /// Takes the item from the list at once, opened or not: `undoDelete` puts
    /// the last one deleted back.
    case delete(id: String)
    case undoDelete
    /// The editor's title and note, as typed: applied by `save`.
    case editTitle(text: String)
    case editNote(text: String)
    /// Applies the editor's draft and closes it: adds the item, or changes
    /// the opened one. A draft with no title stays open, saying so.
    case save
    /// Closes the editor, its draft dropped.
    case cancel
    case open(id: String)
    case back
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

    public static func screen(of state: AppState) -> String {
        if state.editor != nil { return "editor" }
        switch state.path.last {
        case nil: return "list"
        case .detail?: return "detail"
        }
    }

    public static func reduce(_ state: inout AppState, _ action: AppAction, _ world: inout World<AppAction, AppFixtures>) {
        switch action {
        case .delete, .undoDelete, .loaded: break
        case .refresh, .add, .edit, .toggle, .editTitle, .editNote, .save, .cancel, .open, .back: state.offersUndo = false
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
        case .add:
            guard state.list.isLoaded else { return }
            state.editor = Draft()
        case .edit:
            guard case .detail(let id)? = state.path.last, let item = state.items.first(where: { $0.id == id }) else { return }
            state.editor = Draft(id: id, title: item.title, note: item.note)
        case .toggle(id: let id):
            guard let index = state.items.firstIndex(where: { $0.id == id }) else { return }
            var items = state.items
            items[index].done.toggle()
            state.list = .loaded(items)
        case .delete(id: let id):
            guard let index = state.items.firstIndex(where: { $0.id == id }) else { return }
            if state.path.last == .detail(id) { state.path.removeLast() }
            var items = state.items
            let item = items.remove(at: index)
            state.list = .loaded(items)
            state.deletions.append(Deletion(item: item, index: index))
            state.offersUndo = true
        case .undoDelete:
            guard let last = state.deletions.popLast() else { return }
            var items = state.items
            items.insert(last.item, at: min(last.index, items.count))
            state.list = .loaded(items)
        case .editTitle(text: let text):
            state.editor?.title = text
        case .editNote(text: let text):
            state.editor?.note = text
        case .save:
            guard let draft = state.editor else { return }
            guard !draft.isBlank else { state.editor?.untitled = true; return }
            state.editor = nil
            if let id = draft.id {
                var items = state.items
                if let index = items.firstIndex(where: { $0.id == id }) {
                    items[index].title = draft.title
                    items[index].note = draft.note
                }
                state.list = .loaded(items)
            } else {
                state.list = .loaded(state.items + [Item(world.makeID("item"), draft.title, note: draft.note)])
            }
        case .cancel:
            state.editor = nil
        case .open(id: let id):
            guard state.items.contains(where: { $0.id == id }) else { return }
            state.path = [.detail(id)]
        case .back:
            _ = state.path.popLast()
        }
    }

    public static func semantics(of state: AppState) -> [SemanticItem] {
        if let draft = state.editor {
            var shown = [
                SemanticItem(StarterID.editorTitle, role: "title", label: String(localized: draft.id == nil ? StarterWord.newItem : StarterWord.editItem)),
                SemanticItem(StarterID.cancel, role: "button", label: "Cancel"),
                SemanticItem(StarterID.save, role: "button", label: draft.id == nil ? String(localized: StarterWord.add) : "Save"),
                SemanticItem(StarterID.titleField, role: "field", label: "Title"),
                SemanticItem(StarterID.noteField, role: "field", label: "Note"),
            ]
            if draft.untitled { shown.append(SemanticItem(StarterID.untitled, role: "banner", label: "Give the item a title.")) }
            return shown
        }
        switch state.path.last {
        case .detail(let id)?:
            guard let item = state.items.first(where: { $0.id == id }) else { return [] }
            return [
                SemanticItem(StarterID.detailTitle, role: "title", label: item.title),
                SemanticItem(StarterID.edit, role: "button", label: "Edit"),
                SemanticItem(StarterID.delete, role: "button", label: String(localized: StarterWord.deleteItem)),
                SemanticItem(StarterID.toggle, role: "button", label: item.done ? "Mark as Not Done" : "Mark as Done"),
                SemanticItem(StarterID.note, role: "text", label: item.note.isEmpty ? "No Notes" : item.note),
            ]
        case nil:
            var shown = [
                SemanticItem(StarterID.title, role: "title", label: String(localized: StarterWord.items)),
                SemanticItem(StarterID.add, role: "button", label: String(localized: StarterWord.addItem)),
            ]
            switch state.list {
            case .loading:
                shown.append(SemanticItem(StarterID.loading, role: "banner", label: "Loading your items…"))
            case .failed(let reason):
                shown.append(SemanticItem(StarterID.failure, role: "banner", label: reason))
                shown.append(SemanticItem(StarterID.retry, role: "button", label: "Try Again"))
            case .loaded(let items):
                if items.isEmpty {
                    shown.append(SemanticItem(StarterID.empty, role: "banner", label: "No Items Yet"))
                    shown.append(SemanticItem(StarterID.addFirst, role: "button", label: String(localized: StarterWord.addItem)))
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
    public static let empty = "items.empty"
    public static let add = "items.add"
    /// An empty list's own Add Item, in its empty state.
    public static let addFirst = "items.add-first"
    /// The bar a deletion leaves beside the list, and its Undo.
    public static let deleted = "items.deleted"
    public static let undo = "items.undo"
    /// The check in item `id`'s row, where it is a control of its own: on
    /// the iPhone and iPad.
    public static func check(_ id: String) -> String { "\(id).check" }
    /// The opened item, read: its title, its note, and what it offers.
    public static let detailTitle = "detail.title"
    public static let note = "detail.note"
    public static let edit = "detail.edit"
    public static let toggle = "detail.toggle"
    public static let delete = "detail.delete"
    /// The editor, a sheet: its title, its fields, Cancel and Add or Save,
    /// and what it says of a draft saved with no title.
    public static let editorTitle = "editor.title"
    public static let titleField = "editor.title-field"
    public static let noteField = "editor.note-field"
    public static let cancel = "editor.cancel"
    public static let save = "editor.save"
    public static let untitled = "editor.untitled"
}

/// The app's words that several places say: the views, `semantics`, the
/// undo action's name and the tests all read them from here, so renaming
/// one for the app's subject (Add Item → Add Mushroom) is this line and its
/// key in `Localizable.xcstrings`. A view draws one with `Text(_:)`, in the
/// locale its environment gives, and puts one in a sentence as a `Text`
/// interpolated into the sentence's `Text`, never a `String(localized:)`
/// it then shows: that resolves in the process's language, so a capture in
/// another locale (or a user whose app language is not the view's) draws
/// the source's word. `String(localized:)` is for code with no view
/// environment: the undo action's name, `semantics`.
public enum StarterWord {
    public static let items = LocalizedStringResource("Items", bundle: here)
    public static let addItem = LocalizedStringResource("Add Item", bundle: here)
    public static let deleteItem = LocalizedStringResource("Delete Item", bundle: here)
    /// The editor's title, adding an item or changing the opened one, and
    /// its confirmation as it adds.
    public static let newItem = LocalizedStringResource("New Item", bundle: here)
    public static let editItem = LocalizedStringResource("Edit Item", bundle: here)
    public static let add = LocalizedStringResource("Add", bundle: here)

    private static let here = LocalizedStringResource.BundleDescription.atURL(Bundle.module.bundleURL)
}

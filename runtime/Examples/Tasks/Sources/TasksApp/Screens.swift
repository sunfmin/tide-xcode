import SwiftUI
import TideScene

/// The app's root: the list, with what the user opened pushed on top, and
/// what a sheet presents over it.
struct TasksRoot: View {
    let state: TasksState
    let send: (TasksAction) -> Void

    var body: some View {
        screens.sheet(item: Binding(get: { state.sheet }, set: { if $0 == nil { send(.dismiss) } })) { _ in
            ComposeSheet(send: send)
        }
    }

    @ViewBuilder
    private var screens: some View {
        if state.sidebar {
            NavigationSplitView(columnVisibility: .constant(.all)) {
                List { Label("All Tasks", systemImage: "tray") }
                    .navigationTitle("Lists")
            } detail: {
                stack
                    #if os(macOS)
                    // The Mac's composer, in the toolbar as the app template
                    // has it: a field drawn outside the content view.
                    .toolbar {
                        if case .loaded = state.list {
                            ToolbarItem(placement: .navigation) { TaskComposer(draft: state.draft, send: send).frame(width: 240) }
                        }
                    }
                    #endif
            }
            .navigationSplitViewStyle(.balanced)
        } else {
            stack
        }
    }

    /// Whether the composer is the toolbar's, not the list's.
    private var toolbarComposer: Bool {
        #if os(macOS)
        state.sidebar
        #else
        false
        #endif
    }

    private var stack: some View {
        NavigationStack(path: Binding(get: { state.path }, set: { path in
            if path.count < state.path.count { send(.back) }
        })) {
            TaskListScreen(list: state.list, draft: state.draft, composes: !toolbarComposer, send: send)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .detail(let id):
                        if let item = state.items.first(where: { $0.id == id }) {
                            TaskDetailScreen(item: item, send: send)
                        }
                    case .settings:
                        SettingsScreen()
                    }
                }
        }
    }
}

/// The task list: its typed inputs are the list's phase and the draft, and
/// whether it `composes` (the composer leads it, else the toolbar has it).
public struct TaskListScreen: View {
    let list: ListPhase
    let draft: String
    let composes: Bool
    let send: (TasksAction) -> Void

    public init(list: ListPhase, draft: String, composes: Bool = true, send: @escaping (TasksAction) -> Void) {
        self.list = list
        self.draft = draft
        self.composes = composes
        self.send = send
    }

    public var body: some View {
        VStack(spacing: 0) {
            switch list {
            case .loading:
                Spacer()
                ProgressView("Loading tasks").semantic(TasksID.loading)
                Spacer()
            case .failed(let reason):
                notice("exclamationmark.triangle", reason, id: TasksID.failure,
                       button: ("Try Again", TasksID.retry, .refresh))
            case .denied:
                notice("lock", "Tasks needs access to your task list.", id: TasksID.denied,
                       button: ("Allow Access", TasksID.requestAccess, .requestAccess))
            case .loaded(let items):
                if composes { TaskComposer(draft: draft, send: send).padding() }
                if items.isEmpty {
                    notice("checklist", "No tasks yet", id: TasksID.empty, button: nil)
                } else {
                    rows(items)
                }
            }
        }
        .navigationTitle("Tasks")
        .toolbar {
            Button("Settings", systemImage: "gearshape") { send(.openSettings) }
        }
    }


    private func rows(_ items: [TaskItem]) -> some View {
        ScrollViewReader { proxy in
            List(items) { item in
                Button { send(.open(id: item.id)) } label: {
                    Label(item.title, systemImage: item.done ? "checkmark.circle.fill" : "circle")
                        .strikethrough(item.done)
                        .foregroundStyle(item.done ? .secondary : .primary)
                }
                .buttonStyle(.plain)
                .semantic(item.id)
            }
            .scrolls(proxy)
        }
    }

    private func notice(
        _ symbol: String, _ text: String, id: String,
        button: (String, String, TasksAction)?
    ) -> some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: symbol).font(.largeTitle).foregroundStyle(.secondary)
            Text(text).multilineTextAlignment(.center).semantic(id)
            if let (title, buttonID, action) = button {
                Button(title) { send(action) }.buttonStyle(.borderedProminent).semantic(buttonID)
            }
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity)
    }
}

/// One task, opened.
public struct TaskDetailScreen: View {
    let item: TaskItem
    let send: (TasksAction) -> Void

    public init(item: TaskItem, send: @escaping (TasksAction) -> Void) {
        self.item = item
        self.send = send
    }

    public var body: some View {
        Form {
            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)
            Button(item.done ? "Mark as not done" : "Mark as done") { send(.toggle(id: item.id)) }
                .semantic(TasksID.toggle)
            Button("Delete", role: .destructive) { send(.delete(id: item.id)) }
                .semantic(TasksID.delete)
        }
        .formStyle(.grouped)
        .navigationTitle(item.title)
    }
}

/// The app's settings.
public struct SettingsScreen: View {
    public init() {}

    public var body: some View {
        Form {
            LabeledContent("Version", value: "1.0")
            LabeledContent("Tasks are stored", value: "On this device")
        }
        .formStyle(.grouped)
        .navigationTitle("Settings")
    }
}

/// What adds a task: the field its title is typed in, and Add.
struct TaskComposer: View {
    let draft: String
    let send: (TasksAction) -> Void

    var body: some View {
        HStack {
            TextField("New task", text: Binding(get: { draft }, set: { send(.edit(text: $0)) }))
                .textFieldStyle(.roundedBorder)
                .focusable(TasksID.draft)
                .onSubmit { send(.add) }
            Button("Add") { send(.add) }
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
                .semantic(TasksID.add)
        }
    }
}

/// A new task, in a sheet: the day it is due, written in the locale's
/// words, as the app passes nothing into the sheet of its own.
struct ComposeSheet: View {
    /// Mid-January 2027, in every time zone.
    static let due = Date(timeIntervalSince1970: 1_800_000_000)
    let send: (TasksAction) -> Void

    var body: some View {
        NavigationStack {
            Form {
                LabeledContent("Due") {
                    Text(ComposeSheet.due, format: .dateTime.month(.wide)).semantic(TasksID.due)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("New Task")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { send(.dismiss) } }
            }
        }
        #if os(macOS)
        .frame(width: 400, height: 240)
        #endif
    }
}

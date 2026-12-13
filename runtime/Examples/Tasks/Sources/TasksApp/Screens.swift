import SwiftUI
import TideScene

/// The app's root: the list, with what the user opened pushed on top.
struct TasksRoot: View {
    let state: TasksState
    let send: (TasksAction) -> Void

    var body: some View {
        if state.sidebar {
            NavigationSplitView(columnVisibility: .constant(.all)) {
                List { Label("All Tasks", systemImage: "tray") }
                    .navigationTitle("Lists")
            } detail: {
                stack
            }
            .navigationSplitViewStyle(.balanced)
        } else {
            stack
        }
    }

    private var stack: some View {
        NavigationStack(path: Binding(get: { state.path }, set: { path in
            if path.count < state.path.count { send(.back) }
        })) {
            TaskListScreen(list: state.list, draft: state.draft, send: send)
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

/// The task list: its typed inputs are the list's phase and the draft.
public struct TaskListScreen: View {
    let list: ListPhase
    let draft: String
    let send: (TasksAction) -> Void

    public init(list: ListPhase, draft: String, send: @escaping (TasksAction) -> Void) {
        self.list = list
        self.draft = draft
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
                composer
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

    private var composer: some View {
        HStack {
            TextField("New task", text: Binding(get: { draft }, set: { send(.edit(text: $0)) }))
                .textFieldStyle(.roundedBorder)
                .focusable(TasksID.draft)
                .onSubmit { send(.add) }
            Button("Add") { send(.add) }
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
                .semantic(TasksID.add)
        }
        .padding()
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

import SwiftUI
import TideScene

/// The app's root: the list, with what the user opened pushed on top, and
/// what a sheet presents over it.
struct TasksRoot: View {
    let state: TasksState
    let send: (TasksAction) -> Void

    var body: some View {
        // A new task, its due day (mid-January 2027 in every time zone) in
        // the locale's words and its row's label from the app's own catalog,
        // as the app passes nothing into the sheet.
        screens.sheet(isPresented: Binding(get: { state.sheet == .compose }, set: { if !$0 { send(.dismiss) } })) {
            NavigationStack {
                Form {
                    LabeledContent {
                        Text(Date(timeIntervalSince1970: 1_800_000_000), format: .dateTime.month(.wide)).semantic(TasksID.due)
                    } label: {
                        Text("Due", bundle: .module)
                    }
                }
                .formStyle(.grouped)
                .navigationTitle("New Task")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { send(.dismiss) } }
                    // As the starter's Save: no style but its placement on iOS.
                    ToolbarItem(placement: .confirmationAction) {
                        Button { send(.dismiss) } label: { Text("Done") }.keyboardShortcut(.defaultAction)
                    }
                }
            }
            #if os(macOS)
            .frame(width: 400, height: 240)
            #endif
        }
    }

    @ViewBuilder
    private var screens: some View {
        if state.selects {
            NavigationSplitView(columnVisibility: .constant(.all)) {
                TaskSidebar(items: state.items, selected: selected?.id, send: send)
            } detail: {
                if let selected { TaskDetailScreen(item: selected, send: send) } else { Text("No Task Selected") }
            }
            .navigationSplitViewStyle(.balanced)
        } else if state.sidebar {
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

    /// The task opened, if one is.
    private var selected: TaskItem? {
        guard case .detail(let id)? = state.path.last else { return nil }
        return state.items.first { $0.id == id }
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

/// The tasks as a sidebar's rows, which only selecting opens: a row's title
/// is plain text, beside a button of its own.
struct TaskSidebar: View {
    let items: [TaskItem]
    let selected: String?
    let send: (TasksAction) -> Void

    var body: some View {
        List(selection: Binding(get: { selected }, set: { if let id = $0 { send(.open(id: id)) } })) {
            ForEach(items) { item in
                HStack {
                    Text(item.title).semantic(item.id)
                    Spacer()
                    Button("Done", systemImage: item.done ? "checkmark.circle.fill" : "circle") { send(.toggle(id: item.id)) }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.plain)
                }
                // A task done is no longer one to select.
                .selectionDisabled(item.done)
                .tag(item.id)
            }
        }
        .navigationTitle("Tasks")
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

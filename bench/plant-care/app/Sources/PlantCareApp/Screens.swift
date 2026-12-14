import SwiftUI
import TideScene

// The screens in the iOS idiom (design/plan.md): on iPhone one navigation
// stack over one grouped background, a large title on the list alone; on
// iPad (regular width) a split view, the plants in the sidebar and the
// opened one beside them. Adding a plant is a sheet with Cancel and Add.

/// The app's root.
struct AppRoot: View {
    let state: AppState
    let send: (AppAction) -> Void
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var regular: Bool { sizeClass == .regular }
    #else
    private let regular = true
    #endif

    var body: some View {
        root
            .tint(DesignTokens.Colors.accent)
            .sheet(isPresented: Binding(get: { state.adding != nil }, set: { if !$0 { send(.cancelAdding) } })) {
                if let draft = state.adding {
                    AddPlantScreen(draft: draft, missing: state.missing, send: send)
                }
            }
    }

    private var opened: Plant? {
        guard case .detail(let id)? = state.path.last else { return nil }
        return state.plants.first { $0.id == id }
    }

    @ViewBuilder private var root: some View {
        if regular {
            NavigationSplitView {
                PlantListScreen(list: state.list, today: state.today, selected: opened?.id, split: true, send: send)
                    .navigationSplitViewColumnWidth(min: 280, ideal: 320, max: 400)
            } detail: {
                NavigationStack {
                    if let plant = opened {
                        PlantDetailScreen(plant: plant, today: state.today, send: send)
                    } else if !state.plants.isEmpty {
                        ContentUnavailableView {
                            Label { Text("No Plant Selected", bundle: .module) } icon: { Image(systemName: "leaf") }
                        } description: {
                            Text("Choose a plant to see when it needs water.", bundle: .module)
                        }
                    }
                }
            }
            .navigationSplitViewStyle(.balanced)
        } else {
            NavigationStack(path: Binding(get: { state.path }, set: { path in
                if path.count < state.path.count {
                    send(.back)
                } else if path.count > state.path.count, case .detail(let id)? = path.last {
                    send(.open(id: id))
                }
            })) {
                PlantListScreen(list: state.list, today: state.today, selected: nil, split: false, send: send)
                    .navigationDestination(for: Route.self) { route in
                        switch route {
                        case .detail(let id):
                            if let plant = state.plants.first(where: { $0.id == id }) {
                                PlantDetailScreen(plant: plant, today: state.today, send: send)
                            }
                        }
                    }
            }
        }
    }
}

/// The list of plants, the ones that need water first.
public struct PlantListScreen: View {
    let list: ListPhase
    let today: Int
    let selected: String?
    let split: Bool
    let send: (AppAction) -> Void

    public init(list: ListPhase, today: Int, selected: String? = nil, split: Bool = false, send: @escaping (AppAction) -> Void) {
        self.list = list
        self.today = today
        self.selected = selected
        self.split = split
        self.send = send
    }

    public var body: some View {
        content
            .navigationTitle(Text("Plants", bundle: .module))
            .toolbar {
                if case .loaded = list {
                    ToolbarItem(placement: .primaryAction) {
                        Button { send(.startAdding) } label: {
                            Label { Text("Add Plant", bundle: .module) } icon: { Image(systemName: "plus") }
                        }
                        .semantic(PlantID.add)
                    }
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch list {
        case .loading:
            ProgressView { Text("Loading your plants…", bundle: .module) }
                .semantic(PlantID.loading)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let reason):
            ContentUnavailableView {
                Label { Text("Couldn’t Load Plants", bundle: .module) } icon: { Image(systemName: "exclamationmark.triangle") }
            } description: {
                Text(verbatim: reason).semantic(PlantID.failure)
            } actions: {
                Button { send(.refresh) } label: { Text("Try Again", bundle: .module) }
                    .buttonStyle(.borderedProminent)
                    .semantic(PlantID.retry)
            }
        case .loaded(let plants) where plants.isEmpty:
            ContentUnavailableView {
                Label { Text("No Plants Yet", bundle: .module).semantic(PlantID.empty) } icon: { Image(systemName: "leaf") }
            } description: {
                Text("Add your first plant to keep track of when it needs water.", bundle: .module)
            } actions: {
                Button { send(.startAdding) } label: { Text("Add Plant", bundle: .module) }
                    .buttonStyle(.borderedProminent)
            }
        case .loaded(let plants):
            ScrollViewReader { proxy in loaded(plants).scrolls(proxy) }
        }
    }

    private func loaded(_ plants: [Plant]) -> some View {
        let sorted = plants.sorted { $0.daysUntilDue(on: today) < $1.daysUntilDue(on: today) }
        let due = sorted.filter { $0.daysUntilDue(on: today) <= 0 }
        let later = sorted.filter { $0.daysUntilDue(on: today) > 0 }
        return List(selection: split ? Binding(get: { selected }, set: { id in
            if let id, id != selected { send(.open(id: id)) }
        }) : nil) {
            if !due.isEmpty {
                Section { rows(due) } header: { Text("Needs Water", bundle: .module) }
            }
            if !later.isEmpty {
                Section { rows(later) } header: { Text("Coming Up", bundle: .module) }
            }
        }
        .insetGroupedList()
    }

    @ViewBuilder private func rows(_ plants: [Plant]) -> some View {
        ForEach(plants) { plant in
            if split {
                PlantRow(plant: plant, today: today).tag(plant.id)
            } else {
                NavigationLink(value: Route.detail(plant.id)) { PlantRow(plant: plant, today: today) }
            }
        }
    }
}

/// When a plant is due, said in words.
func dueText(_ plant: Plant, today: Int) -> Text {
    let days = plant.daysUntilDue(on: today)
    switch days {
    case ..<(-1): return Text("\(-days) days overdue", bundle: .module)
    case -1: return Text("1 day overdue", bundle: .module)
    case 0: return Text("Due today", bundle: .module)
    case 1: return Text("Due tomorrow", bundle: .module)
    default: return Text("Due in \(days) days", bundle: .module)
    }
}

/// When a plant was last watered, said in words.
func wateredText(_ plant: Plant, today: Int) -> Text {
    let days = plant.daysSinceWatered(on: today)
    switch days {
    case 0: return Text("Watered today", bundle: .module)
    case 1: return Text("Watered yesterday", bundle: .module)
    default: return Text("Watered \(days) days ago", bundle: .module)
    }
}

/// One plant as a row: a drop that fills when it needs water, its name,
/// its room and when it was watered, then when it is due.
struct PlantRow: View {
    let plant: Plant
    let today: Int

    var body: some View {
        let due = plant.daysUntilDue(on: today) <= 0
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.m) {
            // The one bold mark: a filled drop in the accent when it is due.
            Image(systemName: due ? "drop.fill" : "drop")
                .foregroundStyle(due ? DesignTokens.Colors.accent : DesignTokens.Colors.textSecondary)
                .font(DesignTokens.Fonts.body)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                Text(verbatim: plant.name)
                    .font(DesignTokens.Fonts.name)
                    .fixedSize(horizontal: false, vertical: true)
                if !plant.room.isEmpty {
                    Text(verbatim: plant.room)
                        .font(DesignTokens.Fonts.subheadline)
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // Due or overdue says so; otherwise when it was last watered.
                (due ? dueText(plant, today: today) : wateredText(plant, today: today))
                    .font(DesignTokens.Fonts.subheadline)
                    .foregroundStyle(due ? DesignTokens.Colors.textPrimary : DesignTokens.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, DesignTokens.Spacing.xs)
        .accessibilityElement(children: .combine)
        .semantic(plant.id)
    }
}

/// One plant, opened: when it is due, how often to water it, the note, and
/// the one action: Watered Today.
public struct PlantDetailScreen: View {
    let plant: Plant
    let today: Int
    let send: (AppAction) -> Void

    public init(plant: Plant, today: Int, send: @escaping (AppAction) -> Void) {
        self.plant = plant
        self.today = today
        self.send = send
    }

    public var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    dueText(plant, today: today)
                        .font(DesignTokens.Fonts.status)
                        .semantic(PlantID.status)
                    Group {
                        if plant.room.isEmpty {
                            wateredText(plant, today: today)
                        } else {
                            Text(verbatim: "\(plant.room) · ") + wateredText(plant, today: today)
                        }
                    }
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                }
                .padding(.vertical, DesignTokens.Spacing.xs)
                Button { send(.water(id: plant.id)) } label: {
                    Label { Text("Watered Today", bundle: .module) } icon: { Image(systemName: "drop.fill") }
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .semantic(PlantID.water)
            }
            Section {
                Stepper(value: Binding(get: { plant.interval }, set: { send(.setInterval(id: plant.id, days: $0)) }), in: 1...60) {
                    Text("Every \(plant.interval) days", bundle: .module)
                }
                .semantic(PlantID.intervalStepper)
            } header: {
                Text("Watering", bundle: .module)
            }
            Section {
                TextField(text: Binding(get: { plant.note }, set: { send(.setNote(id: plant.id, text: $0)) }), axis: .vertical) {
                    Text("Light, soil, anything to remember", bundle: .module)
                }
                .lineLimit(3...)
                .focusable(PlantID.noteField)
            } header: {
                Text("Note", bundle: .module)
            }
        }
        .navigationTitle(Text(verbatim: plant.name))
        .inlineTitle()
    }
}

/// Adding a plant: a sheet with Cancel and Add.
public struct AddPlantScreen: View {
    let draft: PlantDraft
    let missing: String?
    let send: (AppAction) -> Void

    public init(draft: PlantDraft, missing: String? = nil, send: @escaping (AppAction) -> Void) {
        self.draft = draft
        self.missing = missing
        self.send = send
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(text: Binding(get: { draft.name }, set: { var d = draft; d.name = $0; send(.editDraft(d)) })) {
                        Text("Name", bundle: .module)
                    }
                    .focusable(PlantID.nameField)
                    TextField(text: Binding(get: { draft.room }, set: { var d = draft; d.room = $0; send(.editDraft(d)) })) {
                        Text("Room", bundle: .module)
                    }
                    .focusable(PlantID.roomField)
                } footer: {
                    if missing == PlantID.nameField {
                        Text("Give the plant a name.", bundle: .module).semantic(PlantID.missing)
                    }
                }
                Section {
                    Stepper(value: Binding(get: { draft.interval }, set: { var d = draft; d.interval = $0; send(.editDraft(d)) }), in: 1...60) {
                        Text("Every \(draft.interval) days", bundle: .module)
                    }
                    .semantic(PlantID.intervalStepper)
                } header: {
                    Text("Watering", bundle: .module)
                }
                Section {
                    TextField(text: Binding(get: { draft.note }, set: { var d = draft; d.note = $0; send(.editDraft(d)) }), axis: .vertical) {
                        Text("Light, soil, anything to remember", bundle: .module)
                    }
                    .lineLimit(3...)
                    .focusable(PlantID.noteField)
                } header: {
                    Text("Note", bundle: .module)
                }
            }
            .navigationTitle(Text("New Plant", bundle: .module))
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { send(.cancelAdding) } label: { Text("Cancel", bundle: .module) }
                        .semantic(PlantID.cancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { send(.add) } label: { Text("Add", bundle: .module) }
                        .semantic(PlantID.confirmAdd)
                }
            }
        }
    }
}

extension View {
    /// An inline navigation bar title on iOS; the package also builds on the
    /// Mac for `swift test`, where there is none.
    @ViewBuilder func inlineTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }

    /// The inset grouped list on iOS.
    @ViewBuilder func insetGroupedList() -> some View {
        #if os(iOS)
        listStyle(.insetGrouped)
        #else
        self
        #endif
    }
}

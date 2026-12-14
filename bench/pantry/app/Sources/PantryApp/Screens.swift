import SwiftUI
import TideScene

// The screens in the Mac's idiom (design/plan.md): a split view, the pantry
// grouped by where it is kept in the sidebar, the opened item or the new one
// beside it as a plain pane with a columns form; global actions in the
// toolbar and the menu bar.

/// The app's root.
struct AppRoot: View {
    let state: AppState
    let send: (AppAction) -> Void

    var body: some View {
        NavigationSplitView {
            PantryList(state: state, send: send)
                .navigationSplitViewColumnWidth(min: 240, ideal: 290, max: 380)
        } detail: {
            pane
        }
        .tint(DesignTokens.Colors.accent)
        .controlSize(DesignTokens.Controls.size)
    }

    private var opened: Item? {
        guard case .detail(let id)? = state.path.last else { return nil }
        return state.items.first { $0.id == id }
    }

    @ViewBuilder private var pane: some View {
        if state.path.last == .add {
            AddItemScreen(draft: state.draft, missing: state.missing, today: state.today, send: send)
        } else if let item = opened {
            ItemDetailScreen(item: item, state: state, send: send)
        } else if let used = state.usedUp {
            ContentUnavailableView {
                Label { Text("\(used.name) used up", bundle: .module) } icon: { Image(systemName: "checkmark.circle") }
            } description: {
                Text("It’s off your list. Changed your mind?", bundle: .module)
            } actions: {
                Button { send(.undoUsedUp) } label: { Text("Put It Back", bundle: .module) }
                    .semantic(PantryID.undo)
            }
            .toolbar { addButton }
        } else if !state.items.isEmpty {
            ContentUnavailableView {
                Label { Text("No Item Selected", bundle: .module) } icon: { Image(systemName: "refrigerator") }
            } description: {
                Text("Select an item to see when it expires.", bundle: .module)
            }
            .toolbar { addButton }
        } else {
            ListStatus(list: state.list, send: send)
                .toolbar { if case .loaded = state.list { addButton } }
        }
    }

    private var addButton: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) { AddButton(send: send) }
    }
}

/// The toolbar's Add Item.
struct AddButton: View {
    let send: (AppAction) -> Void
    var body: some View {
        Button { send(.startAdd) } label: {
            Label { Text("Add Item", bundle: .module) } icon: { Image(systemName: "plus") }
        }
        .help(Text("Add an item to your pantry", bundle: .module))
        .semantic(PantryID.add)
    }
}

/// The sidebar: the pantry grouped by location, soonest to expire first.
public struct PantryList: View {
    let state: AppState
    let send: (AppAction) -> Void

    public init(state: AppState, send: @escaping (AppAction) -> Void) {
        self.state = state
        self.send = send
    }

    private var selected: String? {
        if case .detail(let id)? = state.path.last { return id }
        return nil
    }

    public var body: some View {
        content.navigationTitle(Text("Pantry", bundle: .module))
    }

    @ViewBuilder private var content: some View {
        if case .loaded = state.list {
            ScrollViewReader { proxy in list.scrolls(proxy) }
        } else {
            Color.clear
        }
    }

    private var list: some View {
        List(selection: Binding(get: { selected }, set: { id in
            if let id { send(.open(id: id)) } else if selected != nil { send(.back) }
        })) {
            ForEach(Location.allCases, id: \.self) { location in
                let items = state.items(in: location)
                if !items.isEmpty {
                    Section {
                        ForEach(items) { item in
                            Button { send(.open(id: item.id)) } label: {
                                ItemRow(item: item, daysLeft: item.expires)
                            }
                            .buttonStyle(.plain)
                            .tag(item.id)
                            .contextMenu {
                                Button { send(.usedUp(id: item.id)) } label: { Text("Used Up", bundle: .module) }
                            }
                        }
                    } header: {
                        Label { Text(location.titleKey, bundle: .module) } icon: { Image(systemName: location.symbol).imageScale(.small) }
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

/// How soon an item expires, said in words, colored only when it matters.
struct FreshnessText: View {
    let daysLeft: Int
    /// Increased on a selected row: the selection's own text color then
    /// reads better than any status color on the accent.
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        words.foregroundStyle(prominence == .increased ? AnyShapeStyle(.primary) : AnyShapeStyle(color))
    }

    private var freshness: Freshness { Freshness(daysLeft: daysLeft) }

    private var color: Color {
        switch freshness {
        case .expired: return DesignTokens.Colors.statusExpired
        case .today, .soon: return DesignTokens.Colors.statusSoon
        case .fresh: return DesignTokens.Colors.textSecondary
        }
    }

    private var words: Text {
        switch freshness {
        case .expired: return Text("Expired", bundle: .module)
        case .today: return Text("Expires today", bundle: .module)
        case .soon(let days) where days == 1: return Text("Expires tomorrow", bundle: .module)
        case .soon(let days), .fresh(let days): return Text("Expires in \(days) days", bundle: .module)
        }
    }
}

/// One item as a row: its name, wrapping to two lines, then how soon it
/// expires with its quantity trailing.
struct ItemRow: View {
    let item: Item
    let daysLeft: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: item.name)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.s) {
                FreshnessText(daysLeft: daysLeft)
                Spacer(minLength: DesignTokens.Spacing.s)
                Text(verbatim: item.quantity)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
            }
            .font(DesignTokens.Fonts.status)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .semantic(item.id)
    }
}

/// Why the pantry shows no items: loading, failed, denied, or none yet.
struct ListStatus: View {
    let list: ListPhase
    let send: (AppAction) -> Void

    var body: some View {
        switch list {
        case .loading:
            ProgressView { Text("Loading your pantry…", bundle: .module) }
                .semantic(PantryID.loading)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let reason):
            notice("exclamationmark.triangle", Text("Couldn’t Load Your Pantry", bundle: .module), Text(LocalizedStringKey(reason), bundle: .module),
                   id: PantryID.failure, button: (Text("Try Again", bundle: .module), PantryID.retry, .refresh))
        case .denied:
            notice("lock", Text("Access Needed", bundle: .module),
                   Text("Pantry needs access to your saved items to show them.", bundle: .module),
                   id: PantryID.denied, button: (Text("Allow Access", bundle: .module), PantryID.requestAccess, .requestAccess))
        case .loaded(let items) where items.isEmpty:
            ContentUnavailableView {
                Label { Text("Your Pantry Is Empty", bundle: .module).semantic(PantryID.empty) } icon: { Image(systemName: "basket") }
            } description: {
                Text("Add what’s in your fridge, freezer and cupboard to see what to eat first.", bundle: .module)
            } actions: {
                Button { send(.startAdd) } label: { Text("Add First Item", bundle: .module) }
                    .buttonStyle(.borderedProminent)
                    .semantic(PantryID.addFirst)
            }
        case .loaded:
            EmptyView()
        }
    }

    private func notice(_ symbol: String, _ title: Text, _ description: Text, id: String, button: (Text, String, AppAction)) -> some View {
        ContentUnavailableView {
            Label { title } icon: { Image(systemName: symbol) }
        } description: {
            description.semantic(id)
        } actions: {
            Button { send(button.2) } label: { button.0 }
                .buttonStyle(.borderedProminent)
                .semantic(button.1)
        }
    }
}

/// One item, opened: its name once as the pane's heading, how soon it
/// expires, then its facts in a columns form. Used Up is the toolbar's.
public struct ItemDetailScreen: View {
    let item: Item
    let state: AppState
    let send: (AppAction) -> Void

    public init(item: Item, state: AppState, send: @escaping (AppAction) -> Void) {
        self.item = item
        self.state = state
        self.send = send
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.l) {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    Text(verbatim: item.name)
                        .font(DesignTokens.Fonts.title)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .semantic(PantryID.detailName)
                    FreshnessText(daysLeft: item.expires).font(.headline)
                }
                Form {
                    LabeledContent { Text(item.location.titleKey, bundle: .module) } label: { Text("Location", bundle: .module) }
                    LabeledContent { Text(verbatim: item.quantity) } label: { Text("Quantity", bundle: .module) }
                    LabeledContent {
                        Text(state.date(item.expires), format: .dateTime.weekday(.wide).day().month(.wide).year())
                    } label: { Text("Expires", bundle: .module) }
                    LabeledContent {
                        if item.note.isEmpty {
                            Text("No note", bundle: .module).foregroundStyle(DesignTokens.Colors.textSecondary)
                        } else {
                            Text(verbatim: item.note).fixedSize(horizontal: false, vertical: true)
                        }
                    } label: { Text("Note", bundle: .module) }
                }
                .formStyle(.columns)
            }
            .padding(20)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) { AddButton(send: send) }
            ToolbarItem(placement: .confirmationAction) {
                Button { send(.usedUp(id: item.id)) } label: {
                    Label { Text("Used Up", bundle: .module) } icon: { Image(systemName: "checkmark.circle") }
                        .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.borderedProminent)
                .help(Text("Remove this item from your pantry", bundle: .module))
                .semantic(PantryID.usedUp)
            }
        }
    }
}

/// A new item: a columns form at a readable width; Add to Pantry is the
/// toolbar's prominent action, enabled at rest, saying beside the name what
/// it lacks.
public struct AddItemScreen: View {
    let draft: Draft
    let missing: String?
    let today: Date
    let send: (AppAction) -> Void

    public init(draft: Draft, missing: String?, today: Date, send: @escaping (AppAction) -> Void) {
        self.draft = draft
        self.missing = missing
        self.today = today
        self.send = send
    }

    private var calendar: Calendar { Calendar(identifier: .gregorian) }

    private var expiry: Binding<Date> {
        Binding(
            get: { calendar.date(byAdding: .day, value: draft.expires, to: today) ?? today },
            set: { date in
                let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: today), to: calendar.startOfDay(for: date)).day ?? 0
                send(.editExpiry(days))
            })
    }

    public var body: some View {
        ScrollView {
          VStack(alignment: .leading, spacing: DesignTokens.Spacing.m) {
            // The pane's one heading, as the opened item's name is; the
            // window title bar did not localize a module Text.
            Text("New Item", bundle: .module)
                .font(DesignTokens.Fonts.title)
                .accessibilityAddTraits(.isHeader)
            Form {
                Section {
                    TextField(text: Binding(get: { draft.name }, set: { send(.editName($0)) }),
                              prompt: Text("Oat milk", bundle: .module)) {
                        Text("Name", bundle: .module)
                    }
                    .focusable(PantryID.nameField)
                    .onSubmit { send(.saveNew) }
                    if missing == PantryID.nameField {
                        Text("Give the item a name.", bundle: .module)
                            .font(.callout)
                            .foregroundStyle(DesignTokens.Colors.statusExpired)
                            .semantic(PantryID.missing)
                    }
                    Picker(selection: Binding(get: { draft.location }, set: { send(.editLocation($0)) })) {
                        ForEach(Location.allCases, id: \.self) { location in
                            Text(location.titleKey, bundle: .module).tag(location)
                        }
                    } label: { Text("Location", bundle: .module) }
                    .pickerStyle(.radioGroup)
                    .horizontalRadioGroupLayout()
                    TextField(text: Binding(get: { draft.quantity }, set: { send(.editQuantity($0)) }),
                              prompt: Text("1 carton", bundle: .module)) {
                        Text("Quantity", bundle: .module)
                    }
                    DatePicker(selection: expiry, displayedComponents: .date) { Text("Expires", bundle: .module) }
                        .datePickerStyle(.field)
                    TextField(text: Binding(get: { draft.note }, set: { send(.editNote($0)) }),
                              prompt: Text("Optional", bundle: .module), axis: .vertical) {
                        Text("Note", bundle: .module)
                    }
                    .lineLimit(3...6)
                }
            }
            .formStyle(.columns)
            .frame(maxWidth: 420, alignment: .leading)
          }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button { send(.back) } label: { Text("Cancel", bundle: .module) }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button { send(.saveNew) } label: { Text("Add to Pantry", bundle: .module) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .semantic(PantryID.saveNew)
            }
        }
    }
}

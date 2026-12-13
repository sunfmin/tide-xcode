import SwiftUI
import TideScene

// The screens, each in its platform's idiom (design/plan.md): on iOS and
// iPadOS one navigation stack over one grouped background, a large title on
// the list alone; on the Mac a split view, the items in the sidebar and the
// opened one beside them in a plain pane, adding and saving in the toolbar
// and the menu bar.

/// The app's root: the list, with what the user opened beside it on the
/// Mac and pushed on top of it on iOS.
struct AppRoot: View {
    let state: AppState
    let send: (AppAction) -> Void

    var body: some View {
        root
            .tint(DesignTokens.Colors.accent)
            .controlSize(DesignTokens.Controls.size)
    }

    private var opened: Item? {
        guard case .detail(let id)? = state.path.last else { return nil }
        return state.items.first { $0.id == id }
    }

    #if os(macOS)
    private var root: some View {
        NavigationSplitView {
            ItemListScreen(list: state.list, draft: state.draft, missing: state.missing, selected: opened?.id, send: send)
                .navigationSplitViewColumnWidth(min: 220, ideal: 280, max: 360)
        } detail: {
            Group {
                if let item = opened {
                    ItemDetailScreen(item: item, titleDraft: state.titleDraft, missing: state.missing, send: send)
                } else if !state.items.isEmpty {
                    ContentUnavailableView {
                        Label { Text("No Item Selected", bundle: .module) } icon: { Image(systemName: "checklist") }
                    } description: {
                        Text("Select an item to rename it or mark it done.", bundle: .module)
                    }
                } else {
                    ListStatus(list: state.list, send: send)
                }
            }
            .toolbar {
                if case .loaded = state.list {
                    ToolbarItem(placement: .navigation) {
                        ItemComposer(draft: state.draft, missing: state.missing, send: send)
                    }
                }
            }
        }
    }
    #else
    private var root: some View {
        NavigationStack(path: Binding(get: { state.path }, set: { path in
            if path.count < state.path.count {
                send(.back)
            } else if path.count > state.path.count, case .detail(let id)? = path.last {
                send(.open(id: id))
            }
        })) {
            ItemListScreen(list: state.list, draft: state.draft, missing: state.missing, selected: nil, send: send)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .detail(let id):
                        if let item = state.items.first(where: { $0.id == id }) {
                            ItemDetailScreen(item: item, titleDraft: state.titleDraft, missing: state.missing, send: send)
                        }
                    }
                }
        }
    }
    #endif
}

/// The list: its typed inputs are the list's phase, the draft, which field
/// lacks its input, and the item opened beside it on the Mac.
public struct ItemListScreen: View {
    let list: ListPhase
    let draft: String
    let missing: String?
    let selected: String?
    let send: (AppAction) -> Void

    public init(
        list: ListPhase, draft: String, missing: String? = nil, selected: String? = nil,
        send: @escaping (AppAction) -> Void
    ) {
        self.list = list
        self.draft = draft
        self.missing = missing
        self.selected = selected
        self.send = send
    }

    public var body: some View {
        content.navigationTitle(Text("Items", bundle: .module))
    }

    @ViewBuilder private var content: some View {
        if case .loaded(let items) = list {
            ScrollViewReader { proxy in loaded(items).scrolls(proxy) }
        } else {
            #if os(macOS)
            // The pane beside says why there are none.
            Color.clear
            #else
            ListStatus(list: list, send: send)
            #endif
        }
    }

    #if os(macOS)
    /// The sidebar: the items, each opening beside it. Adding is the
    /// toolbar's, as every global action is.
    @ViewBuilder private func loaded(_ items: [Item]) -> some View {
        if items.isEmpty {
            Color.clear
        } else {
            List(selection: Binding(get: { selected }, set: { id in
                if let id { open(id) } else if selected != nil { send(.back) }
            })) {
                ForEach(items) { item in
                    // Pressed as a button, as assistive clients and
                    // recorded flows press it; selected as a row.
                    Button { open(item.id) } label: { ItemRow(item: item) }
                        .buttonStyle(.plain)
                        .tag(item.id)
                }
            }
        }
    }

    /// Opens `id` beside the list, in place of the one opened.
    private func open(_ id: String) {
        guard id != selected else { return }
        if selected != nil { send(.back) }
        send(.open(id: id))
    }
    #else
    /// The list: the items, then the row that adds one, in one grouped
    /// list on one background.
    private func loaded(_ items: [Item]) -> some View {
        List {
            if items.isEmpty {
                Section { ListStatus(list: list, send: send) }
            }
            Section {
                ForEach(items) { item in
                    NavigationLink(value: Route.detail(item.id)) { ItemRow(item: item) }
                        .frame(minHeight: DesignTokens.Controls.minimumTarget)
                }
                ItemComposer(draft: draft, missing: missing, send: send)
            } footer: {
                if missing == StarterID.draft {
                    Text("Type a title first.", bundle: .module).semantic(StarterID.missing)
                }
            }
        }
        .listStyle(.insetGrouped)
    }
    #endif
}

/// Why the list shows no items: loading, failed, denied, or none yet, each
/// with its one action. Nothing while it has items.
struct ListStatus: View {
    let list: ListPhase
    let send: (AppAction) -> Void

    var body: some View {
        switch list {
        case .loading:
            ProgressView { Text("Loading your items…", bundle: .module) }
                .semantic(StarterID.loading)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let reason):
            notice("exclamationmark.triangle", Text("Couldn’t Load Items", bundle: .module), Text(verbatim: reason),
                   id: StarterID.failure, button: (Text("Try Again", bundle: .module), StarterID.retry, .refresh))
        case .denied:
            notice("lock", Text("Access Needed", bundle: .module), Text("This app needs access to your items.", bundle: .module),
                   id: StarterID.denied, button: (Text("Allow Access", bundle: .module), StarterID.requestAccess, .requestAccess))
        case .loaded(let items) where items.isEmpty:
            ContentUnavailableView {
                Label { Text("No Items Yet", bundle: .module).semantic(StarterID.empty) } icon: { Image(systemName: "checklist") }
            } description: {
                Text("Add the first thing you want to get done.", bundle: .module)
            }
        case .loaded:
            EmptyView()
        }
    }

    private func notice(
        _ symbol: String, _ title: Text, _ description: Text, id: String,
        button: (Text, String, AppAction)
    ) -> some View {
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

/// One item as a row: its check, then its title, wrapped.
struct ItemRow: View {
    let item: Item

    var body: some View {
        Label {
            // A long title wraps, as people write them: never cut.
            Text(verbatim: item.title)
                .fixedSize(horizontal: false, vertical: true)
                .strikethrough(item.done)
                .foregroundStyle(item.done ? Color.secondary : Color.primary)
        } icon: {
            // The one bold mark: a done item's check, in the accent.
            Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(item.done ? DesignTokens.Colors.accent : Color.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(doneness(item))
        .semantic(item.id)
    }
}

/// What adds an item: its button and the field its title is typed in.
/// On iOS a row of the list, the button leading in the accent; on the Mac
/// in the toolbar, the field as wide as a title needs, never the window's.
struct ItemComposer: View {
    let draft: String
    let missing: String?
    let send: (AppAction) -> Void

    var body: some View {
        HStack(spacing: DesignTokens.Spacing.s) {
            #if os(macOS)
            field.textFieldStyle(.roundedBorder).frame(width: 240)
            add.help(Text("Add the item", bundle: .module))
            #else
            add.buttonStyle(.borderless)
                .frame(minWidth: DesignTokens.Controls.minimumTarget, minHeight: DesignTokens.Controls.minimumTarget)
            field
            #endif
        }
    }

    /// Add: a plain plus in the Mac toolbar, the accent's filled plus
    /// leading the iPhone's row.
    private var add: some View {
        Button { send(.add) } label: {
            #if os(macOS)
            Label { Text("Add", bundle: .module) } icon: { Image(systemName: "plus") }
            #else
            Label { Text("Add", bundle: .module) } icon: { Image(systemName: "plus.circle.fill") }
                .labelStyle(.iconOnly)
                .font(.title2)
                .foregroundStyle(DesignTokens.Colors.accent)
            #endif
        }
        .semantic(StarterID.add)
    }

    /// The draft's field. On the Mac, where the toolbar has no room below
    /// it, a blank Add is answered in the field's own prompt.
    private var field: some View {
        TextField(text: Binding(get: { draft }, set: { send(.edit(text: $0)) })) {
            missing == StarterID.draft ? Text("Type a title first.", bundle: .module) : Text("New item", bundle: .module)
        }
        .focusable(StarterID.draft)
        .onSubmit { send(.add) }
    }
}

/// One item, opened: its typed inputs are the item, the title being typed
/// for it, and which field lacks its input. The title is said once, in its
/// own field; Save is the toolbar's.
public struct ItemDetailScreen: View {
    let item: Item
    let titleDraft: String
    let missing: String?
    let send: (AppAction) -> Void

    public init(item: Item, titleDraft: String, missing: String? = nil, send: @escaping (AppAction) -> Void) {
        self.item = item
        self.titleDraft = titleDraft
        self.missing = missing
        self.send = send
    }

    public var body: some View {
        content
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { send(.rename) } label: { Text("Save", bundle: .module) }
                        #if os(macOS)
                        .buttonStyle(.borderedProminent)
                        #endif
                        .keyboardShortcut(.defaultAction)
                        .semantic(StarterID.rename)
                }
            }
    }

    private var titleField: some View {
        TextField(text: Binding(get: { titleDraft }, set: { send(.editTitle(text: $0)) }), axis: .vertical) {
            Text("Title", bundle: .module)
        }
        .focusable(StarterID.titleField)
        .onSubmit { send(.rename) }
    }

    private var lacking: some View {
        Text("A title can’t be empty.", bundle: .module).semantic(StarterID.missing)
    }

    private var toggle: some View {
        Button { send(.toggle(id: item.id)) } label: {
            Label {
                Text(item.done ? "Mark as not done" : "Mark as done", bundle: .module)
            } icon: {
                Image(systemName: item.done ? "arrow.uturn.backward.circle" : "checkmark.circle")
            }
        }
        .accessibilityValue(doneness(item))
        .semantic(StarterID.toggle)
    }

    #if os(macOS)
    /// A plain pane, no cards: the title as the pane's heading, on a field's
    /// faint fill at the pane's readable width, so it reads as what Save
    /// saves; then what is done to it.
    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.l) {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.s) {
                    titleField
                        .textFieldStyle(.plain)
                        .font(.title2.weight(.semibold))
                        .padding(.horizontal, DesignTokens.Spacing.s)
                        .padding(.vertical, DesignTokens.Spacing.xs)
                        .background(.quinary, in: RoundedRectangle(cornerRadius: 6))
                        // The text, not its fill, on the pane's leading edge.
                        .padding(.horizontal, -DesignTokens.Spacing.s)
                    if missing == StarterID.titleField { lacking.foregroundStyle(.secondary) }
                }
                toggle.controlSize(.large)
            }
            .padding(20)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    #else
    private var content: some View {
        Form {
            Section {
                titleField.font(.title3.weight(.semibold))
            } footer: {
                if missing == StarterID.titleField { lacking }
            }
            Section { toggle }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
    #endif
}

/// Whether `item` is done, as assistive technologies read it on its row and
/// its toggle.
func doneness(_ item: Item) -> Text {
    item.done ? Text("Done", bundle: .module) : Text("Not done", bundle: .module)
}

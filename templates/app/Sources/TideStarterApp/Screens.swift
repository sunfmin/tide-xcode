import SwiftUI
import TideScene

// The screens, each in its platform's idiom (design/plan.md): on the
// iPhone, and an iPad's compact width, one navigation stack over one grouped
// background, a large title on the list alone; on the Mac and an iPad's
// regular width a split view, the items in the sidebar and the opened one
// beside them. The Mac adds and saves in the toolbar and the menu bar.

/// The app's root: the list, with what the user opened beside it on the
/// Mac and a regular-width iPad, and pushed on top of it on the iPhone.
struct AppRoot: View {
    let state: AppState
    let send: (AppAction) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    #if !os(macOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// An iPad shows the sidebar beside the item in either orientation,
    /// never over it, until the user hides it.
    @State private var columns = NavigationSplitViewVisibility.all
    #endif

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
    private var root: some View { split }
    #else
    @ViewBuilder private var root: some View {
        if sizeClass == .regular { split } else { stack }
    }

    private var stack: some View {
        NavigationStack(path: Binding(get: { state.path }, set: { path in
            if path.count < state.path.count {
                send(.back)
            } else if path.count > state.path.count, case .detail(let id)? = path.last {
                send(.open(id: id))
            }
        })) {
            ItemListScreen(list: state.list, draft: state.draft, missing: state.missing, send: send)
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

    /// The items in the sidebar, the opened one beside them; with none
    /// opened, the pane says why, or asks for one.
    private var split: some View {
        #if os(macOS)
        NavigationSplitView { sidebar } detail: { pane }
        #else
        NavigationSplitView(columnVisibility: $columns) { sidebar } detail: { pane }
            .navigationSplitViewStyle(.balanced)
        #endif
    }

    private var sidebar: some View {
        let width = Self.sidebarWidth(typeSize)
        return ItemListScreen(
            list: state.list, draft: state.draft, missing: state.missing, sidebar: true, selected: opened?.id,
            send: send
        )
        .navigationSplitViewColumnWidth(min: width.min, ideal: width.ideal, max: width.max)
    }

    /// A split view column's width, in points.
    struct ColumnWidth: Equatable {
        let min, ideal, max: CGFloat
    }

    /// The sidebar's width at text size `size`: at an accessibility size
    /// wider, so a title's words stay whole beside its check, not broken
    /// mid-word beside a pane left empty. The Mac keeps `large`.
    static func sidebarWidth(_ size: DynamicTypeSize) -> ColumnWidth {
        size.isAccessibilitySize
            ? ColumnWidth(min: 380, ideal: 420, max: 480)
            : ColumnWidth(min: 220, ideal: 280, max: 360)
    }

    /// Whether the pane's empty state offers its own Add Item: on an iPad,
    /// where nothing else beside it adds; not on the Mac, whose toolbar does.
    #if os(macOS)
    static let invites = false
    #else
    static let invites = true
    #endif

    private var pane: some View {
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
                // On the pane's own plain background, as "No Item Selected"
                // is: the pane keeps its base from state to state. On an
                // iPad an empty list's pane offers Add Item, as the Mac's
                // toolbar does beside it.
                ListStatus(list: state.list, send: send, invites: Self.invites)
            }
        }
        #if os(macOS)
        .toolbar {
            if case .loaded = state.list {
                ToolbarItem(placement: .navigation) {
                    ItemComposer(draft: state.draft, missing: state.missing, send: send)
                }
            }
        }
        #endif
    }
}

#if os(macOS)
extension TideStarter {
    /// The menu bar: what the toolbar and the item offer, with their
    /// shortcuts, disabled where they do not apply rather than hidden. Its
    /// words are the package's catalog's, as the window's are: the app
    /// target's bundle has none, so words written there stay English.
    @MainActor @CommandsBuilder
    public static func commands(_ state: AppState, send: @escaping (AppAction) -> Void) -> some Commands {
        let opened = state.path.last.map { route in
            switch route { case .detail(let id): id }
        }
        CommandGroup(replacing: .newItem) {
            Button { send(.add) } label: { Text("Add Item", bundle: .module) }
                .keyboardShortcut("n")
        }
        CommandGroup(replacing: .saveItem) {
            Button { send(.rename) } label: { Text("Save", bundle: .module) }
                .keyboardShortcut("s")
                .disabled(opened == nil)
        }
        CommandMenu(Text("Item", bundle: .module)) {
            Button { if let id = opened { send(.toggle(id: id)) } } label: {
                Text("Mark as Done or Not Done", bundle: .module)
            }
            .keyboardShortcut("d", modifiers: [.command, .shift])
            .disabled(opened == nil)
        }
    }
}
#endif

/// The list: its typed inputs are the list's phase, the draft, which field
/// lacks its input, whether it is a split view's sidebar, and the item
/// opened beside it there.
public struct ItemListScreen: View {
    let list: ListPhase
    let draft: String
    let missing: String?
    let sidebar: Bool
    let selected: String?
    let send: (AppAction) -> Void

    public init(
        list: ListPhase, draft: String, missing: String? = nil, sidebar: Bool = false, selected: String? = nil,
        send: @escaping (AppAction) -> Void
    ) {
        self.list = list
        self.draft = draft
        self.missing = missing
        self.sidebar = sidebar
        self.selected = selected
        self.send = send
    }

    public var body: some View {
        content
            .navigationTitle(Text("Items", bundle: .module))
            #if !os(macOS)
            .toolbar {
                // An iPad's sidebar adds from its bar, at full strength and
                // in view however long the list: the row after the items
                // is the field the title is typed in.
                if sidebar, case .loaded = list {
                    ToolbarItem(placement: .primaryAction) {
                        Button { send(.add) } label: {
                            Label { Text("Add", bundle: .module) } icon: { Image(systemName: "plus") }
                        }
                        .semantic(StarterID.add)
                    }
                }
            }
            #endif
    }

    @ViewBuilder private var content: some View {
        if case .loaded(let items) = list {
            ScrollViewReader { proxy in
                loaded(items).scrolls(proxy)
                    // A blank Add brings its field into view, where it says
                    // what it lacks and takes the title.
                    .onChange(of: missing) { _, missing in
                        if missing == StarterID.draft { proxy.scrollTo(StarterID.draft, anchor: .bottom) }
                    }
            }
        } else if sidebar {
            // The pane beside says why there are none; the sidebar stays
            // the list it is when loaded, background and all. A List with
            // no rows draws none of its background, so it holds one row
            // that shows nothing and is read by no one.
            List {
                Color.clear.frame(height: 0).listRowBackground(Color.clear).accessibilityHidden(true)
            }
        } else {
            ListStatus(list: list, send: send).alone()
        }
    }

    @ViewBuilder private func loaded(_ items: [Item]) -> some View {
        if sidebar { sidebarList(items) } else { stackList(items) }
    }

    /// The sidebar: the items, each opening beside it. Adding is the
    /// toolbar's, as every global action is: on an iPad the row after the
    /// items is the field its Add reads.
    private func sidebarList(_ items: [Item]) -> some View {
        List(selection: Binding(get: { selected }, set: { id in
            if let id { open(id) } else if selected != nil { send(.back) }
        })) {
            Section {
                ForEach(items) { item in
                    // Pressed as a button, as assistive clients and
                    // recorded flows press it; selected as a row.
                    Button { open(item.id) } label: { ItemRow(item: item) }
                        .buttonStyle(.plain)
                        .tag(item.id)
                }
                composer
            } footer: { lacking }
        }
    }

    /// Opens `id` beside the list, in place of the one opened.
    private func open(_ id: String) {
        guard id != selected else { return }
        if selected != nil { send(.back) }
        send(.open(id: id))
    }

    /// The stack's list: the items, then the row that adds one, in one
    /// grouped list on one background. Never on the Mac.
    @ViewBuilder private func stackList(_ items: [Item]) -> some View {
        #if !os(macOS)
        List {
            if items.isEmpty {
                Section { ListStatus(list: list, send: send) }
            }
            Section {
                ForEach(items) { item in
                    NavigationLink(value: Route.detail(item.id)) { ItemRow(item: item) }
                        .frame(minHeight: DesignTokens.Controls.minimumTarget)
                }
                composer
            } footer: { lacking }
        }
        .listStyle(.insetGrouped)
        #endif
    }

    /// The row that adds an item, and what it lacks: the iPhone's, and the
    /// iPad's field, whose Add is in the sidebar's bar; the Mac's is in the
    /// toolbar.
    @ViewBuilder private var composer: some View {
        #if !os(macOS)
        ItemComposer(draft: draft, missing: missing, button: !sidebar, send: send)
        #endif
    }

    @ViewBuilder private var lacking: some View {
        #if !os(macOS)
        if missing == StarterID.draft {
            Text("Type a title first.", bundle: .module).semantic(StarterID.missing)
        }
        #endif
    }
}

/// Why the list shows no items: loading, failed, denied, or none yet, each
/// with its one action. Nothing while it has items.
struct ListStatus: View {
    let list: ListPhase
    let send: (AppAction) -> Void
    /// Whether an empty list offers Add Item: where it fills a pane with
    /// nothing else beside it that adds.
    var invites = false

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
            // What is accessed and why, so Allow Access says what it will
            // ask: the app names its own (Reminders, Photos, its account).
            notice("lock", Text("Access Needed", bundle: .module),
                   Text("Allow access to your items so the app can show your to-dos and save the ones you add.", bundle: .module),
                   id: StarterID.denied, button: (Text("Allow Access", bundle: .module), StarterID.requestAccess, .requestAccess))
        case .loaded(let items) where items.isEmpty:
            ContentUnavailableView {
                Label { Text("No Items Yet", bundle: .module).semantic(StarterID.empty) } icon: { Image(systemName: "checklist") }
            } description: {
                Text("Add the first thing you want to get done.", bundle: .module)
            } actions: {
                if invites {
                    action(Text("Add Item", bundle: .module), StarterID.addFirst, .add)
                }
            }
        case .loaded:
            EmptyView()
        }
    }

    /// Shown alone in the stack, not in the list's Section: on the grouped
    /// background the list and the opened item sit on, so the screen keeps
    /// its base from state to state. A split view's pane shows it plain.
    func alone() -> some View {
        #if os(macOS)
        self
        #else
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemGroupedBackground))
        #endif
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
            action(button.0, button.1, button.2)
        }
    }

    /// A state's one action, prominent.
    private func action(_ label: Text, _ id: String, _ sent: AppAction) -> some View {
        Button { send(sent) } label: { label }
            .buttonStyle(.borderedProminent)
            #if !os(macOS)
            // 44 pt and more to tap: a regular one is 28.
            .controlSize(.large)
            #endif
            .semantic(id)
    }
}

/// One item as a row: its check, then its title, wrapped.
struct ItemRow: View {
    let item: Item
    /// Increased on a selected row filled with the accent.
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        Label {
            // A long title wraps, as people write them: never cut.
            Text(verbatim: item.title)
                .fixedSize(horizontal: false, vertical: true)
                .strikethrough(item.done)
                .foregroundStyle(style(item.done ? Color.secondary : Color.primary))
        } icon: {
            // The one bold mark: a done item's check, in the accent.
            Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(style(item.done ? DesignTokens.Colors.accent : Color.secondary))
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(doneness(item))
        .semantic(item.id)
    }

    /// `color`, but the selection's own foreground on the accent, where no
    /// other color reads: the accent's check would vanish. Not `.secondary`,
    /// which a link's icon draws in the tint.
    private func style(_ color: Color) -> AnyShapeStyle {
        prominence == .increased ? AnyShapeStyle(.primary) : AnyShapeStyle(color)
    }
}

/// What adds an item: its button and the field its title is typed in.
/// On iOS a row of the list, the button leading in the accent; on the Mac
/// in the toolbar, the field as wide as a title needs, never the window's.
struct ItemComposer: View {
    let draft: String
    let missing: String?
    /// Whether it holds its own Add: not where a bar's Add reads its field.
    var button = true
    let send: (AppAction) -> Void
    @FocusState private var typing: Bool

    var body: some View {
        HStack(spacing: DesignTokens.Spacing.s) {
            #if os(macOS)
            field.textFieldStyle(.roundedBorder).frame(width: 240)
            add.help(Text("Add the item", bundle: .module))
            #else
            if button { add.buttonStyle(.borderless) }
            field
            #endif
        }
        #if !os(macOS)
        .frame(minHeight: DesignTokens.Controls.minimumTarget)
        #endif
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
                // The hit area is the label's: framed here, not around the
                // button, it is the target, not the symbol.
                .frame(minWidth: DesignTokens.Controls.minimumTarget, minHeight: DesignTokens.Controls.minimumTarget)
                .contentShape(Rectangle())
            #endif
        }
        .semantic(StarterID.add)
    }

    /// The draft's field. On the Mac, where the toolbar has no room below
    /// it, a blank Add is answered in the field's own prompt.
    /// The prompt is no name: iOS shows it only while the field is empty
    /// and VoiceOver reads it as the value, so the field is labelled.
    private var field: some View {
        TextField(text: Binding(get: { draft }, set: { send(.edit(text: $0)) })) {
            missing == StarterID.draft ? Text("Type a title first.", bundle: .module) : Text("New item", bundle: .module)
        }
        .accessibilityLabel(Text("New item", bundle: .module))
        .focusable(StarterID.draft)
        // A blank Add, here or in a bar, puts the cursor where the title
        // goes; on appearing too, as a row scrolled into view by it does.
        .focused($typing)
        .onChange(of: missing, initial: true) { _, missing in
            if missing == StarterID.draft { typing = true }
        }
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
        .accessibilityLabel(Text("Title", bundle: .module))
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
            .frame(maxWidth: Self.readable, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    #else
    /// A grouped Form; on a regular-width iPad pane, its sections in a
    /// centred column of the readable width, the pane's background around
    /// them, so a field is no pane-wide bar and a row's label sits by its
    /// control.
    private var content: some View {
        GeometryReader { pane in
            Form {
                Section {
                    titleField.font(.title3.weight(.semibold))
                } footer: {
                    if missing == StarterID.titleField { lacking }
                }
                Section { toggle }
            }
            .contentMargins(.horizontal, Self.margin(pane.size.width), for: .scrollContent)
        }
        .navigationBarTitleDisplayMode(.inline)
    }
    #endif

    /// The widest the item's column reads well, in points: the Mac pane's,
    /// and a regular-width iPad's.
    static let readable: CGFloat = 560

    /// The margin that centres the readable column in an iPad pane `width`
    /// wide; none, the system's inset kept, where the column would fill it.
    /// Outside the iOS branch, so the host's tests reach it.
    static func margin(_ width: CGFloat) -> CGFloat? {
        let margin = (width - readable) / 2
        return margin > 20 ? margin : nil
    }
}

/// Whether `item` is done, as assistive technologies read it on its row and
/// its toggle.
func doneness(_ item: Item) -> Text {
    item.done ? Text("Done", bundle: .module) : Text("Not done", bundle: .module)
}

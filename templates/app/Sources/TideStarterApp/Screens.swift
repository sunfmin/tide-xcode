import SwiftUI
import TideScene

// The screens, each in its platform's idiom (design/plan.md): on the
// iPhone, and an iPad's compact width, one navigation stack over one grouped
// background, a large title on the list alone; on the Mac and an iPad's
// regular width a split view, the items in the sidebar and the opened one
// beside them. A plain + in the list's bar (the Mac's toolbar) adds an
// item, opens it and puts the cursor in its title; an edit applies as it is
// typed, with no Save, as Notes and Reminders keep theirs.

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
            ItemListScreen(list: state.list, send: send)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .detail(let id):
                        if let item = state.items.first(where: { $0.id == id }) {
                            ItemDetailScreen(item: item, send: send)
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
        return ItemListScreen(list: state.list, sidebar: true, selected: opened?.id, send: send)
        .navigationSplitViewColumnWidth(min: width.min, ideal: width.ideal, max: width.max)
        #if !os(macOS)
        .background(SidebarMaximum(width: width.max))
        #endif
    }

    /// A split view column's width, in points.
    struct ColumnWidth: Equatable {
        let min, ideal, max: CGFloat
    }

    /// The sidebar's width at text size `size`: at an accessibility size
    /// wider, so a title's words stay whole under its check, not broken
    /// mid-word beside a pane left empty. The Mac keeps `large`.
    static func sidebarWidth(_ size: DynamicTypeSize) -> ColumnWidth {
        size.isAccessibilitySize
            ? ColumnWidth(min: 380, ideal: 420, max: 480)
            : ColumnWidth(min: 220, ideal: 280, max: 360)
    }

    var pane: some View {
        Group {
            if let item = opened {
                ItemDetailScreen(item: item, send: send)
            } else if !state.items.isEmpty {
                ContentUnavailableView {
                    stateHeading("checklist", Text("No Item Selected", bundle: .module))
                } description: {
                    Text("Select an item to rename it or mark it done.", bundle: .module).foregroundStyle(DesignTokens.Colors.textSecondary)
                }
            } else {
                // On the pane's own plain background, as "No Item Selected"
                // is: the pane keeps its base from state to state.
                ListStatus(list: state.list, send: send)
            }
        }
        #if os(macOS)
        // The window's, which the Mac takes from this column and shows in
        // the Window menu, Mission Control and the Dock: the opened item's
        // name, or the list's with none open.
        .navigationTitle(opened.map(name) ?? Text("Items", bundle: .module))
        #endif
    }
}

#if !os(macOS)
/// Lets the split view around it draw its sidebar up to `width` points.
/// `navigationSplitViewColumnWidth` hands UIKit its ideal width alone, and
/// UIKit's own maximum holds the sidebar at 320 whatever was asked.
private struct SidebarMaximum: UIViewControllerRepresentable {
    let width: CGFloat

    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) { controller.width = width }

    final class Controller: UIViewController {
        var width = UISplitViewController.automaticDimension { didSet { apply() } }

        // Made before it is in the split view, which it then finds.
        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            apply()
        }

        private func apply() {
            guard let split = splitViewController, split.maximumPrimaryColumnWidth != width else { return }
            split.maximumPrimaryColumnWidth = width
        }
    }
}
#endif

#if os(macOS)
extension TideStarter {
    /// The menu bar: what the toolbar and the item offer, with their
    /// shortcuts, disabled where they do not apply rather than hidden; no
    /// Save, as an edit applies as it is typed. Its words are the package's
    /// catalog's, as the window's are: the app target's bundle has none, so
    /// words written there stay English.
    @MainActor @CommandsBuilder
    public static func commands(_ state: AppState, send: @escaping (AppAction) -> Void) -> some Commands {
        let opened = state.path.last.map { route in
            switch route { case .detail(let id): id }
        }
        CommandGroup(replacing: .newItem) {
            Button { send(.add) } label: { Text("Add Item", bundle: .module) }
                .keyboardShortcut("n")
                .disabled(!state.list.isLoaded)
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

/// The list: its typed inputs are the list's phase, whether it is a split
/// view's sidebar, and the item opened beside it there.
public struct ItemListScreen: View {
    let list: ListPhase
    let sidebar: Bool
    let selected: String?
    let send: (AppAction) -> Void

    public init(list: ListPhase, sidebar: Bool = false, selected: String? = nil, send: @escaping (AppAction) -> Void) {
        self.list = list
        self.sidebar = sidebar
        self.selected = selected
        self.send = send
    }

    public var body: some View {
        content
            .navigationTitle(Text("Items", bundle: .module))
            .toolbar {
                // Add: a plain +, the list's own bar's (the Mac's toolbar,
                // over the sidebar), in view however long the list. Disabled
                // where there is no list to add to, never gone: an iPad's
                // sidebar centres its title in a bar without it, so the
                // title would jump as loading ends.
                ToolbarItem(placement: .primaryAction) {
                    Button { send(.add) } label: {
                        Label { Text("Add Item", bundle: .module) } icon: { Image(systemName: "plus") }
                            #if !os(macOS)
                            // The bar gives a lone symbol 42 pt to tap:
                            // framed here, the label is the target.
                            .labelStyle(.iconOnly)
                            .frame(width: DesignTokens.Controls.minimumTarget, height: DesignTokens.Controls.minimumTarget)
                            .contentShape(Rectangle())
                            #endif
                    }
                    #if !os(macOS)
                    .buttonStyle(.borderless)
                    #endif
                    .help(Text("Add Item", bundle: .module))
                    .disabled(!list.isLoaded)
                    .semantic(StarterID.add)
                }
            }
    }

    @ViewBuilder private var content: some View {
        if case .loaded(let items) = list, sidebar || !items.isEmpty {
            ScrollViewReader { proxy in loaded(items).scrolls(proxy) }
        } else if sidebar {
            // The pane beside says why there are none; the sidebar stays
            // the list it is when loaded, background and all.
            sidebarList([])
        } else {
            ListStatus(list: list, send: send).alone()
        }
    }

    @ViewBuilder private func loaded(_ items: [Item]) -> some View {
        if sidebar { sidebarList(items) } else { stackList(items) }
    }

    /// The sidebar: the items, each opening beside it.
    private func sidebarList(_ items: [Item]) -> some View {
        List(selection: Binding(get: { selected }, set: { id in
            if let id { open(id) } else if selected != nil { send(.back) }
        })) {
            // A List with no rows draws none of its background, so it then
            // holds one that shows nothing and is read by no one.
            if items.isEmpty {
                Color.clear.frame(height: 0).listRowBackground(Color.clear).accessibilityHidden(true)
            }
            ForEach(items) { item in
                // Pressed as a button, as assistive clients and recorded
                // flows press it; selected as a row.
                Button { open(item.id) } label: { ItemRow(item: item, selected: item.id == selected) }
                    .buttonStyle(.plain)
                    .tag(item.id)
            }
        }
        // The selected row's fill, under its white text.
        .tint(DesignTokens.Colors.accentFill)
    }

    /// Opens `id` beside the list, in place of the one opened.
    private func open(_ id: String) {
        if id != selected { send(.open(id: id)) }
    }

    /// The stack's list: the items, in one grouped list on one background.
    /// Never on the Mac.
    @ViewBuilder private func stackList(_ items: [Item]) -> some View {
        #if !os(macOS)
        List(items) { item in
            NavigationLink(value: Route.detail(item.id)) { ItemRow(item: item) }
        }
        .listStyle(.insetGrouped)
        #endif
    }
}

/// A full-pane state's heading, in the primary text color on every platform:
/// the Mac's own is a grey paler than the sentence under it.
@MainActor
private func stateHeading(_ symbol: String, _ title: some View) -> some View {
    Label { title.foregroundStyle(DesignTokens.Colors.textPrimary) } icon: { Image(systemName: symbol) }
}

/// Why the list shows no items: loading, failed, denied, or none yet, each
/// with its one action (none yet: Add Item, beside the bar's +). Nothing
/// while it has items.
struct ListStatus: View {
    let list: ListPhase
    var loading = Text("Loading your items…", bundle: .module)
    let send: (AppAction) -> Void

    var body: some View {
        switch list {
        case .loading:
            // Each line centred, where a translation or a large size wraps, in
            // the app's quiet grey: the system's is too faint to read.
            ProgressView { loading.multilineTextAlignment(.center).foregroundStyle(DesignTokens.Colors.textSecondary) }
                .semantic(StarterID.loading)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let reason):
            notice("exclamationmark.triangle", Text("Couldn’t Load Items", bundle: .module), Text(LocalizedStringKey(reason), bundle: .module),
                   id: StarterID.failure, button: (Text("Try Again", bundle: .module), StarterID.retry, .refresh))
        case .denied:
            // What is refused and what it is for: the app names its own
            // (Reminders, Photos). The system asks once, so the button is Settings.
            // A screen before that one prompt has one button, Continue (AD-104).
            notice("lock", Text("Access Is Off", bundle: .module),
                   Text(LocalizedStringKey(TideStarter.denial), bundle: .module),
                   id: StarterID.denied, button: (Text(LocalizedStringKey(TideStarter.openSettings), bundle: .module), StarterID.openSettings, .openSettings))
        case .loaded(let items) where items.isEmpty:
            ContentUnavailableView {
                stateHeading("checklist", Text("No Items Yet", bundle: .module).semantic(StarterID.empty))
            } description: {
                Text("Add the first thing you want to get done.", bundle: .module).foregroundStyle(DesignTokens.Colors.textSecondary)
            } actions: {
                action(Text("Add Item", bundle: .module), StarterID.addFirst, .add)
            }
        case .loaded:
            EmptyView()
        }
    }

    /// Shown alone in the stack, in place of the list: centred on the grouped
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
            stateHeading(symbol, title)
        } description: {
            description.foregroundStyle(DesignTokens.Colors.textSecondary).semantic(id)
        } actions: {
            action(button.0, button.1, button.2)
        }
    }

    /// A state's one action, prominent.
    private func action(_ label: Text, _ id: String, _ sent: AppAction) -> some View {
        Button { send(sent) } label: { label }
            .buttonStyle(.borderedProminent)
            .tint(DesignTokens.Colors.accentFill)
            #if !os(macOS)
            // 44 pt and more to tap: a regular one is 28.
            .controlSize(.large)
            #endif
            .semantic(id)
    }
}

/// One item as a row: its check, then its title, wrapped, every line of it
/// at one edge; "New Item" while its title is still to be typed. That and a
/// done item's title are quiet, but not on the selected row: the
/// Mac fills it with a grey, the cursor in the item's field, on which quiet
/// text does not read.
struct ItemRow: View {
    let item: Item
    /// The sidebar's selected row, whatever its fill.
    var selected = false
    /// Increased on a selected row filled with the accent.
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        Label {
            // A long title wraps, as people write them: never cut.
            name(item)
            // The Mac's sidebar sets its rows to one line.
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .strikethrough(item.done)
            .foregroundStyle(style(!selected && (item.done || item.isBlank) ? DesignTokens.Colors.textSecondary : Color.primary))
        } icon: {
            // The one bold mark: a done item's check, in the accent.
            Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(style(item.done ? DesignTokens.Colors.accent : Color.secondary))
        }
        .labelStyle(RowLabelStyle())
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

/// A row's label: the system's, its icon beside its text, but at an
/// accessibility size the icon above it. There a List's own wraps the text
/// back under the icon, so its lines, and any the app adds under the title,
/// start at different edges.
private struct RowLabelStyle: LabelStyle {
    @Environment(\.dynamicTypeSize) private var typeSize

    func makeBody(configuration: Configuration) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                configuration.icon
                configuration.title
            }
        } else {
            Label(configuration)
        }
    }
}

/// One item, opened: its typed input is the item. Its title is said once,
/// in its own field, beside the Mac window's title, and applies as it is
/// typed: a selected item is no modal, so there is no Save. An untitled
/// one, just added, opens with the cursor in its title.
public struct ItemDetailScreen: View {
    let item: Item
    let send: (AppAction) -> Void
    @FocusState private var naming: Bool

    public init(item: Item, send: @escaping (AppAction) -> Void) {
        self.item = item
        self.send = send
    }

    /// A grouped form, on the Mac as on an iPad: a row's label sits by its
    /// value, the values in one column. In a pane wider than the readable
    /// width its sections are a centred column of that width, the pane's
    /// background around them, so a field is no pane-wide bar.
    public var body: some View {
        GeometryReader { pane in
            Form {
                #if os(macOS)
                // The action under the title's box, as System Settings has
                // its own: a button alone in a box is a bar of nothing.
                Section { titleField } footer: {
                    toggle.frame(maxWidth: .infinity, alignment: .trailing)
                }
                #else
                Section { titleField }
                Section { toggle }
                #endif
            }
            .formStyle(.grouped)
            #if os(macOS)
            .contentMargins(.horizontal, Self.margin(pane.size.width), for: .scrollContent)
            #else
            // Counted from the form's edges, which run under the sidebar's
            // glass: past what it covers, the safe area's insets.
            .contentMargins(.leading, Self.margin(pane.size.width).map { $0 + pane.safeAreaInsets.leading }, for: .scrollContent)
            .contentMargins(.trailing, Self.margin(pane.size.width).map { $0 + pane.safeAreaInsets.trailing }, for: .scrollContent)
            #endif
        }
        #if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private var titleField: some View {
        TextField(text: Binding(get: { item.title }, set: { send(.editTitle(text: $0)) }), axis: .vertical) {
            Text("Title", bundle: .module)
        }
        #if !os(macOS)
        .font(.title3.weight(.semibold))
        #endif
        .accessibilityLabel(Text("Title", bundle: .module))
        .focusable(StarterID.titleField)
        .focused($naming)
        .task(id: item.id) { if item.title.isEmpty { naming = true } }
        .onSubmit { naming = false }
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

    /// The widest the item's column reads well, in points: the Mac pane's,
    /// and a regular-width iPad's.
    static let readable: CGFloat = 560

    /// The margin that centres the readable column in a pane `width` wide;
    /// none, the system's inset kept, where the column would fill it.
    static func margin(_ width: CGFloat) -> CGFloat? {
        let margin = (width - readable) / 2
        return margin > 20 ? margin : nil
    }
}

/// What `item` is called, on its row and as the Mac window's title: its
/// title, or "New Item" while that is blank.
func name(_ item: Item) -> Text {
    item.isBlank ? Text("New Item", bundle: .module) : Text(verbatim: item.title)
}

/// Whether `item` is done, as assistive technologies read it on its row and
/// its toggle.
func doneness(_ item: Item) -> Text {
    item.done ? Text("Done", bundle: .module) : Text("Not done", bundle: .module)
}

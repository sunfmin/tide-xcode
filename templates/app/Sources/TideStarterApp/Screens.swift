import SwiftUI
import TideScene

// The screens, each in its platform's idiom (design/plan.md): on the
// iPhone, and an iPad's compact width, one navigation stack over one grouped
// background, a large title on the list alone; on the Mac and an iPad's
// regular width a split view, the items in the sidebar and the opened one
// beside them. The opened item is read, its title, its state and its note;
// its editing waits behind Edit, in a sheet, as Contacts and Reminders'
// details keep theirs. A plain + in the list's bar (the Mac's toolbar) opens
// that sheet on a new item, the cursor in its title. Deleting asks nothing
// first: the list offers Undo, and so does the system's own.

/// The app's root: the list, with what the user opened beside it on the
/// Mac and a regular-width iPad, and pushed on top of it on the iPhone.
struct AppRoot: View {
    let state: AppState
    let send: (AppAction) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.undoManager) private var undoManager
    @State private var deletionUndo = DeletionUndo()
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
            .onChange(of: state.deletions) { _, deletions in deletionUndo.follow(deletions, undoManager, send: send) }
            // The editor: closed by its Cancel or by Add or Save, not swiped
            // away, which would drop what was typed unasked.
            .sheet(isPresented: Binding(get: { state.editor != nil }, set: { if !$0, state.editor != nil { send(.cancel) } })) {
                if let draft = state.editor {
                    ItemEditorScreen(draft: draft, send: send)
                        .interactiveDismissDisabled()
                        .tint(DesignTokens.Colors.accent)
                }
            }
            // What people wrote, in the face of the catalog's words beside it.
            .typesetInItsLocale()
    }

    private var opened: Item? { Self.opened(in: state) }

    /// The item beside the list in `state`, which the pane shows and the
    /// sidebar selects: the one the user opened, none with none. An app that opens its first item first (`help
    /// design`, the pane) ends the return with `?? state.items.first`, and
    /// the starter's tests follow it.
    static func opened(in state: AppState) -> Item? {
        let id: String? = if case .detail(let id)? = state.path.last { id } else { nil }
        return state.items.first { $0.id == id }
    }

    /// The Mac window's title in `state`, shown as written, or nil for the
    /// list's word, "Items": the opened item's name, which the starter's
    /// title test holds the window to. An app titled by something else
    /// changes this, not the test: a one-thread conversation, whose window
    /// is the thread, answers the other voice's name whether or not a turn
    /// is open (`help screens`, A conversation).
    static func windowTitle(in state: AppState) -> String? {
        opened(in: state).map(name)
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
            ItemListScreen(list: state.list, undoable: state.undoable != nil, send: send)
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
        // The window's least size: below it a column would be cut.
        NavigationSplitView { sidebar } detail: { pane.frame(minWidth: Self.paneLeast.width, minHeight: Self.paneLeast.height) }
        #else
        NavigationSplitView(columnVisibility: $columns) { sidebar } detail: { pane }
            .navigationSplitViewStyle(.balanced)
            // Collapsed at compact width (an iPhone Duo folded), the split
            // view leaves its columns detail-only: shown again, unfolded,
            // the list stands beside the item as before, its place kept.
            .onAppear { columns = .all }
        #endif
    }

    private var sidebar: some View {
        let width = Self.sidebarWidth(typeSize)
        return ItemListScreen(list: state.list, sidebar: true, selected: opened?.id, undoable: state.undoable != nil, send: send)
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

    /// The least size the Mac's pane is made: its form's title and buttons whole.
    static let paneLeast = CGSize(width: 360, height: 320)

    /// The Mac window's least size, below which what the root shows is cut:
    /// the sidebar's least beside the pane's. A root of another shape (`help
    /// design`'s `wide`) sets it to its own content's and keeps the window
    /// to it, as the starter's test holds it.
    static let least = CGSize(width: sidebarWidth(.large).min + paneLeast.width, height: paneLeast.height)

    /// Beside the sidebar: the opened item, or with none the system's few
    /// words, as a to-do opens nothing first. An app whose pane holds more
    /// before a selection opens its first item or shows what no row does,
    /// never the rows again nor one figure blown up (`help design`).
    var pane: some View {
        Group {
            if let item = opened {
                ItemDetailScreen(item: item, send: send)
            } else {
                unopened.background { Self.paneGround?.ignoresSafeArea() }
            }
        }
        #if os(macOS)
        // The window's, which the Mac takes from this column and shows in
        // the Window menu, Mission Control and the Dock.
        .navigationTitle(Self.windowTitle(in: state).map { Text(verbatim: $0) } ?? Text(StarterWord.items))
        #endif
    }
}

extension AppRoot {
    /// The pane's ground with nothing opened. On iOS the grouped grey an
    /// opened item's form stands on, so the pane keeps its base from state
    /// to state: the sidebar beside it is white in light, and a white pane
    /// would leave the window one undivided field, no edge between its
    /// columns, while the list is empty, loading or failed (AD-011). The
    /// Mac's sidebar has a ground of its own beside the pane's: none.
    static var paneGround: Color? {
        #if os(macOS)
        nil
        #else
        DesignTokens.Colors.surfaceGrouped
        #endif
    }

    /// Beside the sidebar with nothing opened: "No Item Selected", or why
    /// the list shows no items.
    @ViewBuilder fileprivate var unopened: some View {
        if !state.items.isEmpty {
            ContentUnavailableView {
                stateHeading("checklist", Text("No Item Selected", bundle: .module))
            } description: {
                Text("Select an item to read its note or mark it done.", bundle: .module).foregroundStyle(DesignTokens.Colors.textSecondary)
            }
        } else {
            ListStatus(list: state.list, send: send).readable()
        }
    }
}

/// Hands each deletion to the system's Undo: the Mac's Edit menu (⌘Z, ⇧⌘Z),
/// the iPhone's shake and the iPad's three-finger swipe. It follows the
/// state, so a deletion is registered however it was asked for, and one the
/// list's own Undo took back is withdrawn.
@MainActor
final class DeletionUndo {
    /// One deletion registered: a target of its own, so it is withdrawn alone.
    private final class Step {
        let id: String
        init(_ id: String) { self.id = id }
    }

    /// Those the system's Undo would take back, the last one last.
    private var steps: [Step] = []

    func follow(_ deletions: [Deletion], _ manager: UndoManager?, send: @escaping (AppAction) -> Void) {
        guard let manager else { return }
        while steps.count > deletions.count { manager.removeAllActions(withTarget: steps.removeLast()) }
        for deletion in deletions.dropFirst(steps.count) {
            let step = Step(deletion.item.id)
            // Each a step of its own, where the event holds no group open.
            let grouped = manager.groupsByEvent
            if !grouped { manager.beginUndoGrouping() }
            deleted(step, manager, send)
            if !grouped { manager.endUndoGrouping() }
        }
    }

    /// Registered before it is sent, so `follow` finds nothing to do.
    private func deleted(_ step: Step, _ manager: UndoManager, _ send: @escaping (AppAction) -> Void) {
        steps.append(step)
        register(step, manager) { [weak self] in
            guard let self else { return }
            steps.removeAll { $0 === step }
            register(step, manager) { [weak self] in
                self?.deleted(step, manager, send)
                send(.delete(id: step.id))
            }
            send(.undoDelete)
        }
    }

    private func register(_ step: Step, _ manager: UndoManager, _ act: @escaping @MainActor () -> Void) {
        manager.registerUndo(withTarget: step) { _ in MainActor.assumeIsolated(act) }
        manager.setActionName(String(localized: StarterWord.deleteItem))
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
    /// shortcuts, disabled where they do not apply rather than hidden, and
    /// while the editor's sheet is open. Its words are the package's
    /// catalog's, as the window's are: the app target's bundle has none, so
    /// words written there stay English.
    @MainActor @CommandsBuilder
    public static func commands(_ state: AppState, send: @escaping (AppAction) -> Void) -> some Commands {
        let opened = state.editor != nil ? nil : state.path.last.map { route in
            switch route { case .detail(let id): id }
        }
        CommandGroup(replacing: .newItem) {
            Button { send(.add) } label: { Text(StarterWord.addItem) }
                .keyboardShortcut("n")
                .disabled(!state.list.isLoaded || state.editor != nil)
        }
        CommandMenu(Text("Item", bundle: .module)) {
            Button { send(.edit) } label: { Text(StarterWord.editItem) }
                .keyboardShortcut("e")
                .disabled(opened == nil)
            Button { if let id = opened { send(.toggle(id: id)) } } label: {
                Text("Mark as Done or Not Done", bundle: .module)
            }
            .keyboardShortcut("d", modifiers: [.command, .shift])
            .disabled(opened == nil)
            Divider()
            // Not ⌘⌫, which in the item's title deletes to the line's start.
            Button { if let id = opened { send(.delete(id: id)) } } label: { Text(StarterWord.deleteItem) }
                .keyboardShortcut(.delete, modifiers: [.command, .shift])
                .disabled(opened == nil)
        }
    }
}
#endif

/// The list: its typed inputs are the list's phase, whether it is a split
/// view's sidebar, the item opened beside it there, and whether it offers to
/// undo a deletion.
public struct ItemListScreen: View {
    let list: ListPhase
    let sidebar: Bool
    let selected: String?
    let undoable: Bool
    let send: (AppAction) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(list: ListPhase, sidebar: Bool = false, selected: String? = nil, undoable: Bool = false, send: @escaping (AppAction) -> Void) {
        self.list = list
        self.sidebar = sidebar
        self.selected = selected
        self.undoable = undoable
        self.send = send
    }

    public var body: some View {
        placed
            .navigationTitle(Text(StarterWord.items))
            .toolbar {
                // Add: a plain +, the list's own bar's (the Mac's toolbar,
                // over the sidebar), in view however long the list. Disabled
                // where there is no list to add to, never gone: an iPad's
                // sidebar centres its title in a bar without it, so the
                // title would jump as loading ends.
                ToolbarItem(placement: .primaryAction) {
                    Button { send(.add) } label: {
                        Label { Text(StarterWord.addItem) } icon: { Image(systemName: "plus") }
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
                    .help(Text(StarterWord.addItem))
                    .disabled(!list.isLoaded)
                    .semantic(StarterID.add)
                }
            }
    }

    /// The list and, from a deletion to the next thing done, its undo bar.
    @ViewBuilder private var placed: some View {
        Self.placing(content, sidebar: sidebar, undoable: undoable, send: send)
    }

    /// `content` and, while `undoable`, the undo bar. On the Mac the bar is
    /// at the top whatever the list is, as the window's foot holds no control
    /// (AD-019), and it stands over the content in a stack, never in a scroll
    /// view's top inset: the toolbar's scroll edge blurs what stands there,
    /// and `review check` read the bar's words at 1.01:1 under `wide` on
    /// macOS 27.2. Elsewhere a sidebar has no ground of its own to hide a row
    /// behind the bar, so the bar stands under it; the stack's floats over
    /// its foot.
    @ViewBuilder static func placing(
        _ content: some View, sidebar: Bool, undoable: Bool, send: @escaping (AppAction) -> Void
    ) -> some View {
        #if os(macOS)
        VStack(spacing: 0) {
            if undoable { UndoBar(sidebar: sidebar, send: send) }
            content
        }
        #else
        if sidebar {
            VStack(spacing: 0) {
                content
                // A line where the rows end: cut on one color, they look broken.
                if undoable { Divider(); UndoBar(sidebar: sidebar, send: send) }
            }
        } else {
            content.safeAreaInset(edge: .bottom) { if undoable { UndoBar(sidebar: sidebar, send: send) } }
        }
        #endif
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
                #if os(macOS)
                Button { open(item.id) } label: { ItemRow(item: item, selected: item.id == selected) }
                    .buttonStyle(.plain)
                    .contextMenu { commands(item) }
                    .tag(item.id)
                #else
                tickable(item, inset: DesignTokens.Spacing.s) { open(item.id) }
                    .tag(item.id)
                #endif
            }
        }
        #if os(macOS)
        .onDeleteCommand { if let selected { send(.delete(id: selected)) } }
        #endif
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
            tickable(item, inset: DesignTokens.Spacing.m)
        }
        .listStyle(.insetGrouped)
        #endif
    }

    #if os(macOS)
    /// A row's context menu: what the Item menu does to the opened one.
    @ViewBuilder private func commands(_ item: Item) -> some View {
        Button { send(.toggle(id: item.id)) } label: { Text(item.done ? "Mark as Not Done" : "Mark as Done", bundle: .module) }
        Divider()
        Button(role: .destructive) { send(.delete(id: item.id)) } label: { Text(StarterWord.deleteItem) }
    }
    #else
    /// A row that, swiped, offers Delete, as the opened item's bar does.
    private func tickable(_ item: Item, inset: CGFloat, open: (() -> Void)? = nil) -> some View {
        TickableRow(item: item, selected: item.id == selected, inset: inset, toggle: { send(.toggle(id: item.id)) }, open: open)
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) { send(.delete(id: item.id)) } label: {
                Label { Text(StarterWord.deleteItem) } icon: { Image(systemName: "trash") }
            }
        }
    }
    #endif
}

/// A full-pane state's heading, in the primary text color on every platform:
/// the Mac's own is a grey paler than the sentence under it.
@MainActor
private func stateHeading(_ symbol: String, _ title: some View) -> some View {
    Label { title.foregroundStyle(DesignTokens.Colors.textPrimary) } icon: { Image(systemName: symbol) }
}

/// Why the list shows no items: loading, failed, or none yet, each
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
            // the app's quiet grey: the system's is too faint to read. The
            // spinner too, as nobody presses it: iOS's takes the tint.
            ProgressView { loading.multilineTextAlignment(.center).foregroundStyle(DesignTokens.Colors.textSecondary) }
                .tint(DesignTokens.Colors.textSecondary)
                .semantic(StarterID.loading)
                // A margin, as ContentUnavailableView gives the other states.
                .padding(.horizontal, DesignTokens.Spacing.m)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let reason):
            notice("exclamationmark.triangle", Text("Couldn’t Load Items", bundle: .module), Text(LocalizedStringKey(reason), bundle: .module),
                   id: StarterID.failure, button: (Text("Try Again", bundle: .module), StarterID.retry, .refresh))
        case .loaded(let items) where items.isEmpty:
            ContentUnavailableView {
                stateHeading("checklist", Text("No Items Yet", bundle: .module).semantic(StarterID.empty))
            } description: {
                Text("Add the first thing you want to get done.", bundle: .module).foregroundStyle(DesignTokens.Colors.textSecondary)
            } actions: {
                action(Text(StarterWord.addItem), StarterID.addFirst, .add)
            }
        case .loaded:
            EmptyView()
        }
    }

    /// Shown alone in the stack, in place of the list: centred on the grouped
    /// background the list and the opened item sit on, so the screen keeps
    /// its base from state to state, its lines a readable length in a window
    /// as wide as an iPad's (AD-169). A split view's pane shows it on the
    /// pane's own ground (`AppRoot.paneGround`), `readable()` alone.
    /// Content on another ground (a drawing or a grid on `surfaceBase`)
    /// passes it as `ground`, so the states keep that one instead.
    func alone(on ground: Color? = nil) -> some View {
        #if os(macOS)
        self
        #else
        readable().background(ground ?? Color(uiColor: .systemGroupedBackground))
        #endif
    }

    /// Centred in what holds it, its lines no wider than the readable
    /// column: an app's own failure sentence runs across no pane as wide as
    /// a 13-inch iPad's beside its sidebar, nor a Mac's widened window.
    func readable() -> some View {
        frame(maxWidth: ItemDetailScreen.readable)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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

#if os(macOS)
/// One item as a row: its check, then its title. The Mac ticks it from its
/// menus and from the opened item.
struct ItemRow: View {
    let item: Item
    /// The sidebar's selected row, whatever its fill.
    var selected = false

    var body: some View {
        Label { ItemTitle(item: item, selected: selected) } icon: { ItemCheck(item: item) }
            .accessibilityElement(children: .combine)
            .accessibilityValue(doneness(item))
            .semantic(item.id)
    }
}
#endif

/// An item's title in its row, wrapped. A done item's is quiet, but not on
/// the selected row, whose fill no quiet text reads on.
struct ItemTitle: View {
    let item: Item
    var selected = false
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        // A long title wraps, as people write them: never cut.
        Text(verbatim: name(item))
            // The Mac's sidebar sets its rows to one line.
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            // A to-do's: done means gone from what is left. An app whose
            // done means something else keeps it only for the reason its
            // plan gives (design/plan.md, Layout, "Kept:").
            .strikethrough(item.done)
            .foregroundStyle(prominence.style(!selected && item.done ? DesignTokens.Colors.textSecondary : Color.primary))
    }
}

/// An item's check in its row, the one bold mark: a done item's, in the
/// accent.
struct ItemCheck: View {
    let item: Item
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
            .foregroundStyle(prominence.style(item.done ? DesignTokens.Colors.accent : Color.secondary))
    }
}

extension BackgroundProminence {
    /// `color`, but the selection's own foreground on the accent, where no
    /// other color reads: the accent's check would vanish. Increased on a
    /// selected row filled with the accent. Not `.secondary`, which a link's
    /// icon draws in the tint.
    fileprivate func style(_ color: Color) -> AnyShapeStyle {
        self == .increased ? AnyShapeStyle(.primary) : AnyShapeStyle(color)
    }
}

/// One item as the iPhone's and iPad's row: ticked by its check, opened by
/// the rest of it. No Label: a List's row hides its
/// icon from VoiceOver, and at the accessibility sizes wraps the title back
/// under it, so its lines start at two edges; there the check stands above.
struct TickableRow: View {
    let item: Item
    var selected = false
    /// How far both targets run past the row's text, up and down, into what
    /// the List leaves there: the row keeps its height, and no target
    /// reaches the next row's.
    let inset: CGFloat
    let toggle: () -> Void
    /// Opens the item beside the list; nil where a stack's link does, on top.
    var open: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 0))
        layout {
            Button(action: toggle) {
                // The target runs to the title.
                ItemCheck(item: item)
                    .imageScale(.large)
                    .frame(minWidth: DesignTokens.Controls.minimumTarget, minHeight: DesignTokens.Controls.minimumTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
            // Plain, not borderless, whose tint would hide it on the selection.
            .buttonStyle(.plain)
            .padding(.top, stacked ? inset : 0)
            .accessibilityLabel(Text(item.done ? "Mark “\(name(item))” as not done" : "Mark “\(name(item))” as done", bundle: .module))
            // Done or not by its value, as the row says it. Its selected
            // trait is the List's, of the opened row; a done item's symbol
            // brings its own, which goes.
            .accessibilityValue(doneness(item))
            .accessibilityAddTraits(.isToggle)
            .accessibilityRemoveTraits(.isSelected)
            .semantic(StarterID.check(item.id))
            opener(stacked)
                .accessibilityValue(doneness(item))
                .semantic(item.id)
        }
        .padding(.vertical, -inset)
    }

    @ViewBuilder private func opener(_ stacked: Bool) -> some View {
        let title = ItemTitle(item: item, selected: selected)
            .padding(.top, stacked ? DesignTokens.Spacing.xs : inset)
            .padding(.bottom, inset)
            .frame(maxWidth: .infinity, minHeight: DesignTokens.Controls.minimumTarget, alignment: .leading)
            .contentShape(Rectangle())
        if let open {
            Button(action: open) { title }.buttonStyle(.plain)
        } else {
            NavigationLink(value: Route.detail(item.id)) { title }
        }
    }
}

/// One item, opened, to be read: its typed input is the item. It shows its
/// title once, whether it is done, and its note, which its row does not; its
/// editing waits behind Edit, in the editor's sheet. On the iPhone and iPad
/// the title heads the page, whole however long, and the bar takes it once
/// the heading has scrolled out (`PageHeading`); on the Mac the window's
/// title, over the pane, says it.
public struct ItemDetailScreen: View {
    let item: Item
    let send: (AppAction) -> Void
    #if !os(macOS)
    @State private var heading = PageHeading()
    #endif

    public init(item: Item, send: @escaping (AppAction) -> Void) {
        self.item = item
        self.send = send
    }

    /// A grouped form of text, on the Mac as on an iPad: nothing in it is a
    /// field. In a pane wider than the readable width its sections are a
    /// centred column of that width, the pane's background around them, as
    /// a reading pane keeps its lines a readable length.
    public var body: some View {
        GeometryReader { pane in ScrollViewReader { proxy in
            Form {
                #if os(macOS)
                // Its commands under the last box, at its two ends, as System
                // Settings has its own: a button alone in a box is a bar of
                // nothing.
                Section {
                    doneness(item).frame(maxWidth: .infinity, alignment: .leading)
                } header: {
                    Text("Status", bundle: .module).foregroundStyle(DesignTokens.Colors.textSecondary)
                }
                Section { note } header: { noteHeader } footer: {
                    HStack {
                        delete
                        Spacer()
                        edit
                        toggle
                    }
                }
                #else
                Section { toggle } header: {
                    Text(verbatim: item.title).pageHeading($heading).semantic(StarterID.detailTitle)
                }
                Section { note } header: { noteHeader }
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
            .named(Text(verbatim: item.title), once: $heading)
            #endif
            // The note, the last thing in it, may be taller than the screen.
            .scrolls(proxy, anchor: .bottom)
        } }
        #if !os(macOS)
        .toolbar {
            ToolbarItem(placement: .primaryAction) { edit }
            // The trash in a capsule of its own, apart from Edit: one
            // placement's items share one glass capsule on iPadOS (AD-071).
            if #available(iOS 26.0, *) { ToolbarSpacer(.fixed, placement: .primaryAction) }
            ToolbarItem(placement: .primaryAction) { delete }
        }
        #endif
    }

    private var noteHeader: some View {
        Text("Note", bundle: .module).foregroundStyle(DesignTokens.Colors.textSecondary)
    }

    /// The note as written, its lines kept; one with none says so, quietly.
    /// One `Text` whichever it says, never an if/else: a Mac Form scrolls to
    /// no ID given to one (`help design`), and a scenario scrolls to the note.
    private var note: some View {
        (item.note.isEmpty ? Text("No Notes", bundle: .module) : Text(verbatim: item.note))
        .foregroundStyle(item.note.isEmpty ? DesignTokens.Colors.textSecondary : DesignTokens.Colors.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
        .semantic(StarterID.note)
    }

    /// Opens the editor's sheet on the item: in the bar on the iPhone and
    /// iPad, under the box on the Mac, where it takes the root's accent as
    /// the toggle does, and only Delete the label's colour.
    private var edit: some View {
        Button { send(.edit) } label: {
            Text("Edit", bundle: .module)
                #if !os(macOS)
                // Whole in any locale: the bar's capsule keeps the width
                // "Edit" takes, and broke "Editar" (gl) after its fifth letter.
                // Its margin is the word's own: the capsule adds about 5 pt,
                // and a word wider than the target would touch its ends.
                .fixedSize()
                .padding(.horizontal, DesignTokens.Spacing.s)
                .frame(minWidth: DesignTokens.Controls.minimumTarget, minHeight: DesignTokens.Controls.minimumTarget)
                .contentShape(Rectangle())
                #endif
        }
        #if !os(macOS)
        .buttonStyle(.borderless)
        #endif
        .semantic(StarterID.edit)
    }

    /// The Mac's beside its toggle, under the box; the iPhone's and iPad's a
    /// trash in the bar.
    private var delete: some View {
        // In the label's color, not the accent: it is not the thing to do
        // next. No destructive role: its red on the button's fill is 2.5:1,
        // and Undo takes the deletion back.
        Button { send(.delete(id: item.id)) } label: {
            #if os(macOS)
            Text(StarterWord.deleteItem)
            #else
            Label { Text(StarterWord.deleteItem) } icon: { Image(systemName: "trash") }
                .labelStyle(.iconOnly)
                .frame(width: DesignTokens.Controls.minimumTarget, height: DesignTokens.Controls.minimumTarget)
                .contentShape(Rectangle())
            #endif
        }
        #if !os(macOS)
        .buttonStyle(.borderless)
        #endif
        .tint(DesignTokens.Colors.textPrimary)
        .semantic(StarterID.delete)
    }

    private var toggle: some View {
        Button { send(.toggle(id: item.id)) } label: {
            Label {
                Text(item.done ? "Mark as Not Done" : "Mark as Done", bundle: .module)
            } icon: {
                Image(systemName: item.done ? "arrow.uturn.backward.circle" : "checkmark.circle")
            }
            // The Mac's is a button in the box's footer, no row: it keeps
            // the system's label, with no column in it.
            #if !os(macOS)
            .labelStyle(WrappingLabelStyle())
            #endif
        }
        .accessibilityValue(doneness(item))
        .semantic(StarterID.toggle)
    }

    /// The most characters a line of body text holds and still reads well,
    /// as `review check`'s `readable_width` counts them: a line's width over
    /// half its points.
    static let lineMost: CGFloat = 80

    /// The Mac's body text, in points; an iPhone's and an iPad's is 17.
    static let macBody: CGFloat = 13

    /// The widest the item's column reads well, in points: the Mac pane's,
    /// and a regular-width iPad's. Body text across it, at the column's
    /// margin of `Spacing.m` a side, holds `lineMost` characters a line at
    /// the Mac's body size: 80 × 6.5 + 2 × 16 = 552 pt.
    static let readable: CGFloat = lineMost * macBody / 2 + 2 * DesignTokens.Spacing.m

    /// The margin that centres the readable column in a pane `width` wide;
    /// none, the system's inset kept, where the column would fill it.
    static func margin(_ width: CGFloat) -> CGFloat? {
        let margin = (width - readable) / 2
        return margin > 20 ? margin : nil
    }
}

/// The editor, a sheet over what is shown: an item's title and note, as
/// typed, applied by Add (a new item) or Save (the opened one) and dropped
/// by Cancel. Add and Save are enabled at rest: pressed with no title, the
/// sheet stays and says what it lacks. A new item's opens with the cursor in
/// its title. On the iPhone and iPad its name ("New Item") heads the form,
/// whole at any size, and the bar takes it once that has scrolled out
/// (`PageHeading`); on the Mac the sheet's title says it.
public struct ItemEditorScreen: View {
    let draft: Draft
    let send: (AppAction) -> Void
    @FocusState private var naming: Bool
    #if !os(macOS)
    @State private var heading = PageHeading()
    #endif

    public init(draft: Draft, send: @escaping (AppAction) -> Void) {
        self.draft = draft
        self.send = send
    }

    public var body: some View {
        NavigationStack { ScrollViewReader { proxy in
            Form {
                Section {
                    field("Title", draft.title) { .editTitle(text: $0) }
                    .focusable(StarterID.titleField)
                    .focused($naming)
                    .task { if draft.title.isEmpty { await askForTheCursor() } }
                } header: {
                    #if !os(macOS)
                    Text(sheetName).pageHeading($heading).semantic(StarterID.editorTitle)
                    #endif
                } footer: {
                    if draft.untitled {
                        Text("Give the item a title.", bundle: .module)
                            .foregroundStyle(DesignTokens.Colors.textPrimary)
                            .semantic(StarterID.untitled)
                    }
                }
                Section {
                    note
                }
            }
            .formStyle(.grouped)
            #if os(macOS)
            .navigationTitle(Text(sheetName))
            // The title stands over the note's leading edge: what scrolls
            // under it would be read through it.
            .clipped()
            #else
            .named(Text(sheetName), once: $heading)
            #endif
            // The note, the last thing in it, may be taller than the screen.
            .scrolls(proxy, anchor: .bottom)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { send(.cancel) } label: { Text("Cancel", bundle: .module) }
                        .semantic(StarterID.cancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { send(.save) } label: { draft.id == nil ? Text(StarterWord.add) : Text("Save", bundle: .module) }
                        // The sheet's one thing to do, prominent: the
                        // Mac's confirmation is its default button already.
                        // Either is filled with the tint, under white text:
                        // the fill's, as the sheet's text tint is too light
                        // for white on it in dark.
                        #if !os(macOS)
                        .buttonStyle(.borderedProminent)
                        #endif
                        .tint(DesignTokens.Colors.accentFill)
                        .semantic(StarterID.save)
                }
            }
        } }
        #if os(macOS)
        .frame(minWidth: ItemDetailScreen.readable * 0.75, minHeight: 280)
        #endif
    }

    private var sheetName: LocalizedStringResource { draft.id == nil ? StarterWord.newItem : StarterWord.editItem }

    /// The note's field. The Mac's form aligns a field it labels to its
    /// trailing edge, whatever `multilineTextAlignment` asks, so a long
    /// note's lines would each start at another place: there the label
    /// stands over the field, whose lines start at the leading edge.
    @ViewBuilder private var note: some View {
        let field = field("Note", draft.note) { .editNote(text: $0) }
            .lineLimit(4...)
            .focusable(StarterID.noteField)
        #if os(macOS)
        LabeledContent { field.labelsHidden() } label: { Text("Note", bundle: .module) }
            .labeledContentStyle(LabelOverContent())
            // Scrolled to whole, the box's margin under the last line too.
            .id(StarterID.noteField)
        #else
        field
        #endif
    }

    /// A field named `key`, its name said once. iOS's form draws no label,
    /// so the name is the prompt, in the quiet grey: its own is too faint to
    /// read. The Mac's grouped form draws the label at the field's leading
    /// edge, so the field there has no prompt: the same words again at its
    /// trailing edge would say the name twice. VoiceOver reads the Mac's
    /// label; iOS gives a vertical field's none to it (iOS 27.2), so there
    /// the name is given again.
    private func field(_ key: LocalizedStringKey, _ text: String, _ edit: @escaping (String) -> AppAction) -> some View {
        let name = Text(key, bundle: .module)
        #if os(macOS)
        let prompt: Text? = nil
        #else
        let prompt: Text? = name.foregroundStyle(DesignTokens.Colors.textSecondary)
        #endif
        let field = TextField(text: Binding(get: { text }, set: { send(edit($0)) }), prompt: prompt, axis: .vertical) { name }
        #if os(macOS)
        return field
        #else
        return field.accessibilityLabel(name)
        #endif
    }

    /// Puts the cursor in the title, asking again until the field has it, for
    /// a second at most: SwiftUI asks the window once for each request, and
    /// drops it, `naming` still false, when the window refuses.
    private func askForTheCursor() async {
        for _ in 0..<20 where !naming && !Task.isCancelled {
            naming = true
            try? await Task.sleep(for: .milliseconds(50))
        }
    }
}

#if os(macOS)
/// A row's label over its content, both from the leading edge.
private struct LabelOverContent: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            configuration.label
            configuration.content
        }
    }
}
#endif

/// A Form row's label, as `TickableRow` lays out its own: at the
/// accessibility sizes the symbol stands above the words, which the system
/// would wrap back under it, their lines starting at two edges. Below those
/// the symbols share one column, so the words of rows whose symbols differ
/// in width start at one edge.
struct WrappingLabelStyle: LabelStyle {
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Holds a wide symbol (`mountain.2`) at the body size, and grows with it.
    #if os(macOS)
    @ScaledMetric private var column: CGFloat = 26
    #else
    @ScaledMetric private var column: CGFloat = 32
    #endif

    func makeBody(configuration: Configuration) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                configuration.icon
                configuration.title
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.s) {
                configuration.icon.frame(width: column, alignment: .leading)
                configuration.title
            }
        }
    }
}

/// A fact of an opened item, a Form's row to be read: its symbol, its label
/// and its value, the value trailing on the label's line where both fit
/// whole. Where they do not, and at the accessibility sizes, the value
/// starts under the label's words, at their edge: `LabeledContent` starts
/// it under the symbol. Symbol and value are the app's quiet grey; a value
/// that warns sets its own colour. `id` is its semantic ID: the value's, as
/// `LabeledContent` gives it, and the row's to scroll to, where a Form
/// finds it off the screen; `semantic(_:)` on the row names both texts.
struct PropertyRow<Value: View>: View {
    let id: String
    let label: Text
    let symbol: String
    @ViewBuilder let value: Value
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Label {
            if typeSize.isAccessibilitySize {
                stacked
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.s) {
                        label
                        Spacer(minLength: 0)
                        quiet
                    }
                    stacked
                }
            }
        } icon: {
            Image(systemName: symbol).foregroundStyle(DesignTokens.Colors.textSecondary)
        }
        .labelStyle(WrappingLabelStyle())
        .id(id)
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            label
            quiet
        }
    }

    private var quiet: some View {
        value.foregroundStyle(DesignTokens.Colors.textSecondary).accessibilityIdentifier(id)
    }
}

#if !os(macOS)
/// Where a page's or a sheet's heading is, against the bar over it: the
/// heading, which `Text.pageHeading(_:)` draws, says its name while any of
/// it shows, and the bar, by `View.named(_:once:)`, once none does, as
/// Contacts and the App Store name a page. Never both, and a name too long
/// for the bar is whole in the heading.
struct PageHeading: Equatable {
    enum Place { case below, crossing, gone }

    /// The bar's lower edge, in the window.
    fileprivate var bar: CGFloat = 0
    /// Where the heading last was, laid out.
    fileprivate var laid = Place.below
    /// Whether the Form holds it: a List drops a header scrolled far off,
    /// which then reports no place, and never makes one a page opens past.
    fileprivate var held = false

    var place: Place { held ? laid : .gone }

    /// Where a heading from `top` to `bottom` is, under a bar down to `bar`.
    static func place(_ top: CGFloat, _ bottom: CGFloat, under bar: CGFloat) -> Place {
        if top > bar { .below } else if bottom > bar { .crossing } else { .gone }
    }
}

extension Text {
    /// A page's or a sheet's heading, on the ground above its first box, as
    /// Contacts heads a card: its first section's header, not a row, whose
    /// box would read as a field. Bold, wrapped whole at any size.
    fileprivate func pageHeading(_ heading: Binding<PageHeading>) -> some View {
        let bar = heading.wrappedValue.bar
        return font(.title2.weight(.bold))
            .foregroundStyle(DesignTokens.Colors.textPrimary)
            .textCase(nil)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: PageHeading.Place.self) {
                let words = $0.frame(in: .global)
                return PageHeading.place(words.minY, words.maxY, under: bar)
            } action: { heading.wrappedValue.laid = $0 }
            .onAppear { heading.wrappedValue.held = true }
            .onDisappear { heading.wrappedValue.held = false }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, DesignTokens.Spacing.s)
            .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// Names the bar over this Form `name` once its `heading` has scrolled
    /// out, and nothing before. Once scrolled the bar has the Form's own
    /// ground, opaque, so what passes under it is read through none of its
    /// buttons nor its title: iOS's hard scroll edge only blurs it. Not at
    /// rest, where the bar would be a band of its own. `onGlass` in an
    /// inspector (`help layout`), whose ground is the system's glass.
    fileprivate func named(_ name: Text, once heading: Binding<PageHeading>, onGlass: Bool = false) -> some View {
        let place = heading.wrappedValue.place
        return onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { heading.wrappedValue.bar = $0 }
            .barGround(scrolled: place != .below, onGlass: onGlass)
            .navigationTitle(place == .gone ? name : Text(verbatim: ""))
            .navigationBarTitleDisplayMode(.inline)
    }

    /// The ground of the bar over this Form. No color is an inspector's
    /// glass: one given its bar is a white band in light and is seen through
    /// in dark. There the bar has none, and the Form is drawn only below it.
    @ViewBuilder private func barGround(scrolled: Bool, onGlass: Bool) -> some View {
        if onGlass {
            toolbarBackground(.hidden, for: .navigationBar)
                .mask { Rectangle().ignoresSafeArea(edges: [.horizontal, .bottom]) }
        } else {
            toolbarBackground(DesignTokens.Colors.surfaceGrouped, for: .navigationBar)
                .toolbarBackground(scrolled ? .visible : .automatic, for: .navigationBar)
        }
    }
}
#endif

/// What `item` is called, on its row and as the Mac window's title: its
/// title. The one place it is said: an app whose items
/// are called otherwise (a log's entry by its day) changes it here, and the
/// starter's title test reads the window's title through it.
func name(_ item: Item) -> String {
    item.title
}

/// Whether `item` is done, as assistive technologies read it on its row and
/// its toggle.
func doneness(_ item: Item) -> Text {
    item.done ? Text("Done", bundle: .module) : Text("Not done", bundle: .module)
}

/// What a deletion leaves: its words and its Undo, in a bar at the list's
/// edge (`ItemListScreen` places it). `words` is the app's sentence for a
/// deletion, `label` its Undo; a test gives longer ones.
struct UndoBar: View {
    let sidebar: Bool
    var words = Text("Item Deleted", bundle: .module)
    var label = Text("Undo", bundle: .module)
    let send: (AppAction) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.barRadius)
        // The words beside Undo while both fit whole on one line, at any
        // size; otherwise Undo under them, so a long word of a translation,
        // the words' or Undo's, is never broken inside.
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: DesignTokens.Spacing.s) { sentence; undo }
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.s) { sentence; undo }
        }
        // At the edge of the rows' text, 4 pt further in on the iPhone.
        .padding(.horizontal, DesignTokens.Spacing.m + (sidebar ? 0 : DesignTokens.Spacing.xs))
        .padding(.vertical, typeSize.isAccessibilitySize ? DesignTokens.Spacing.s : DesignTokens.Spacing.xs)
        .background(Self.barColor, in: shape)
        // A row, and a sidebar, is the bar's own color, or nearly: its edge
        // shows it.
        .overlay { shape.strokeBorder(.separator, lineWidth: 1) }
        .padding(.horizontal, DesignTokens.Spacing.m)
        .padding(.vertical, DesignTokens.Spacing.s)
        // The stack's rows end above it, on the list's own ground.
        .background { if !sidebar { Self.groundColor.ignoresSafeArea() } }
    }

    private var sentence: some View {
        words
            .frame(maxWidth: .infinity, alignment: .leading)
            .semantic(StarterID.deleted)
    }

    private var undo: some View {
        Button { send(.undoDelete) } label: {
            // Whole at its ideal width, never wrapped: beside the words
            // only while that fits, else `ViewThatFits` takes the stack.
            label
                .fixedSize()
                .frame(minWidth: DesignTokens.Controls.minimumTarget, minHeight: DesignTokens.Controls.minimumTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(DesignTokens.Colors.accent)
        .semantic(StarterID.undo)
    }

    /// A row's own, by the system's name: the design system of a project made
    /// before `surface.row` has no token for it.
    private static var barColor: Color {
        #if os(macOS)
        Color(nsColor: .controlBackgroundColor)
        #else
        Color(uiColor: .secondarySystemGroupedBackground)
        #endif
    }

    /// The stack's list's own, by the system's name for the same reason.
    private static var groundColor: Color {
        #if os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color(uiColor: .systemGroupedBackground)
        #endif
    }

    /// Under half the bar's height: the Mac's is 32 pt, and an edge drawn
    /// round corners of half of it breaks at the bar's two ends.
    private static var barRadius: CGFloat {
        #if os(macOS)
        DesignTokens.Spacing.s
        #else
        DesignTokens.Spacing.m
        #endif
    }
}

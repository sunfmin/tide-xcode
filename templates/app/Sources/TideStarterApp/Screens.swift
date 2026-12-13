import SwiftUI
import TideScene

/// The app's root: the list, with what the user opened pushed on top.
struct AppRoot: View {
    let state: AppState
    let send: (AppAction) -> Void

    var body: some View {
        NavigationStack(path: Binding(get: { state.path }, set: { path in
            if path.count < state.path.count { send(.back) }
        })) {
            ItemListScreen(list: state.list, draft: state.draft, send: send)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .detail(let id):
                        if let item = state.items.first(where: { $0.id == id }) {
                            ItemDetailScreen(item: item, titleDraft: state.titleDraft, send: send)
                        }
                    }
                }
        }
        .tint(DesignTokens.Colors.accent)
        .controlSize(DesignTokens.Controls.size)
    }
}

/// The list: its typed inputs are the list's phase and the draft.
public struct ItemListScreen: View {
    let list: ListPhase
    let draft: String
    let send: (AppAction) -> Void

    public init(list: ListPhase, draft: String, send: @escaping (AppAction) -> Void) {
        self.list = list
        self.draft = draft
        self.send = send
    }

    public var body: some View {
        VStack(spacing: 0) {
            switch list {
            case .loading:
                Spacer()
                ProgressView { Text("Loading", bundle: .module) }.semantic(StarterID.loading)
                Spacer()
            case .failed(let reason):
                notice("exclamationmark.triangle", Text(verbatim: reason), id: StarterID.failure,
                       button: (Text("Try Again", bundle: .module), StarterID.retry, .refresh))
            case .denied:
                notice("lock", Text("This app needs access to your items.", bundle: .module), id: StarterID.denied,
                       button: (Text("Allow Access", bundle: .module), StarterID.requestAccess, .requestAccess))
            case .loaded(let items):
                composer
                if items.isEmpty {
                    notice("checklist", Text("No items yet", bundle: .module), id: StarterID.empty, button: nil)
                } else {
                    rows(items)
                }
            }
        }
        .background(DesignTokens.Colors.surfaceBase)
        .navigationTitle(Text("Items", bundle: .module))
    }

    private var composer: some View {
        HStack(spacing: DesignTokens.Spacing.s) {
            TextField(text: Binding(get: { draft }, set: { send(.edit(text: $0)) })) {
                Text("New item", bundle: .module)
            }
            .textFieldStyle(.roundedBorder)
            .focusable(StarterID.draft)
            .onSubmit { send(.add) }
            Button { send(.add) } label: { Text("Add", bundle: .module) }
                .frame(minHeight: DesignTokens.Controls.minimumTarget)
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
                .semantic(StarterID.add)
        }
        .padding(DesignTokens.Spacing.m)
    }

    private func rows(_ items: [Item]) -> some View {
        ScrollViewReader { proxy in
            List(items) { item in
                Button { send(.open(id: item.id)) } label: {
                    Label(item.title, systemImage: item.done ? "checkmark.circle.fill" : "circle")
                        .font(DesignTokens.Fonts.body)
                        .strikethrough(item.done)
                        .foregroundStyle(item.done ? DesignTokens.Colors.textSecondary : DesignTokens.Colors.textPrimary)
                }
                .buttonStyle(.plain)
                .frame(minHeight: DesignTokens.Controls.minimumTarget)
                .accessibilityValue(doneness(item))
                .semantic(item.id)
            }
            .scrolls(proxy)
        }
    }

    private func notice(
        _ symbol: String, _ text: Text, id: String,
        button: (Text, String, AppAction)?
    ) -> some View {
        VStack(spacing: DesignTokens.Spacing.m) {
            Spacer()
            Image(systemName: symbol).font(.largeTitle).foregroundStyle(DesignTokens.Colors.textSecondary)
            text.font(DesignTokens.Fonts.body).multilineTextAlignment(.center).semantic(id)
            if let (title, buttonID, action) = button {
                Button { send(action) } label: { title.font(DesignTokens.Fonts.button) }
                    .buttonStyle(.borderedProminent)
                    .semantic(buttonID)
            }
            Spacer()
        }
        .padding(DesignTokens.Spacing.m)
        .frame(maxWidth: .infinity)
    }
}

/// One item, opened: its typed inputs are the item and the title being
/// typed for it.
public struct ItemDetailScreen: View {
    let item: Item
    let titleDraft: String
    let send: (AppAction) -> Void

    public init(item: Item, titleDraft: String, send: @escaping (AppAction) -> Void) {
        self.item = item
        self.titleDraft = titleDraft
        self.send = send
    }

    private var canRename: Bool {
        let title = titleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        return !title.isEmpty && title != item.title
    }

    public var body: some View {
        Form {
            Text(verbatim: item.title).font(DesignTokens.Fonts.title).semantic(StarterID.detailTitle)
            HStack(spacing: DesignTokens.Spacing.s) {
                TextField(text: Binding(get: { titleDraft }, set: { send(.editTitle(text: $0)) })) {
                    Text("Title", bundle: .module)
                }
                .focusable(StarterID.titleField)
                .onSubmit { send(.rename) }
                Button { send(.rename) } label: { Text("Save", bundle: .module) }
                    .frame(minHeight: DesignTokens.Controls.minimumTarget)
                    .disabled(!canRename)
                    .semantic(StarterID.rename)
            }
            Button { send(.toggle(id: item.id)) } label: {
                Text(item.done ? "Mark as not done" : "Mark as done", bundle: .module)
            }
            .accessibilityValue(doneness(item))
            .semantic(StarterID.toggle)
        }
        .formStyle(.grouped)
        .navigationTitle(Text(verbatim: item.title))
    }
}

/// Whether `item` is done, as assistive technologies read it on its row and
/// its toggle.
func doneness(_ item: Item) -> Text {
    item.done ? Text("Done", bundle: .module) : Text("Not done", bundle: .module)
}

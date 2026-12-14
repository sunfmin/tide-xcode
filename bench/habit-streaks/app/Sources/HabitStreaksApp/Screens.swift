import SwiftUI
import TideScene

// The screens, each in its platform's idiom (design/plan.md): on the iPhone
// one navigation stack over one grouped background, a large title on the
// list alone, the new-habit form in a sheet; on the Mac a split view, the
// habits in the sidebar and the opened one beside them, New Habit in the
// toolbar, the form in a sheet over the window.

/// The app's root.
struct AppRoot: View {
    let state: AppState
    let send: (AppAction) -> Void
    /// Handed to the sheet: a Mac sheet is a window of its own and does not
    /// inherit the presenting view's locale.
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        root
            .tint(DesignTokens.Colors.accent)
            .sheet(isPresented: Binding(get: { state.draft != nil }, set: { if !$0 { send(.cancel) } })) {
                if let draft = state.draft {
                    NewHabitForm(draft: draft, missing: state.missing, send: send)
                        .tint(DesignTokens.Colors.accent)
                        .environment(\.locale, locale)
                        .environment(\.dynamicTypeSize, typeSize)
                }
            }
    }

    #if os(macOS)
    private var root: some View {
        NavigationSplitView {
            HabitList(habits: state.habits, sidebar: true, selected: state.opened?.id, send: send)
                .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 360)
        } detail: {
            Group {
                if let habit = state.opened {
                    HabitDetail(habit: habit, send: send)
                } else if state.habits.isEmpty {
                    EmptyHabits(send: send)
                } else {
                    ContentUnavailableView {
                        Label { Text("No Habit Selected", bundle: .module) } icon: { Image(systemName: "flame") }
                    } description: {
                        Text("Select a habit to see its streak.", bundle: .module)
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { send(.compose) } label: {
                        Label { Text("New Habit", bundle: .module) } icon: { Image(systemName: "plus") }
                            .labelStyle(.titleAndIcon)
                    }
                    .buttonStyle(.borderedProminent)
                    .semantic(HabitID.compose)
                }
            }
        }
    }
    #else
    private var root: some View {
        NavigationStack(path: Binding(get: { state.path }, set: { path in
            if path.count < state.path.count { send(.back) }
        })) {
            HabitList(habits: state.habits, sidebar: false, selected: nil, send: send)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button { send(.compose) } label: {
                            Label { Text("New Habit", bundle: .module) } icon: { Image(systemName: "plus") }
                        }
                        .semantic(HabitID.compose)
                    }
                }
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .detail(let id):
                        if let habit = state.habits.first(where: { $0.id == id }) {
                            HabitDetail(habit: habit, send: send)
                        }
                    }
                }
        }
    }
    #endif
}

/// The habits, each with today's check and its streak.
public struct HabitList: View {
    let habits: [Habit]
    let sidebar: Bool
    let selected: String?
    let send: (AppAction) -> Void

    public init(habits: [Habit], sidebar: Bool, selected: String?, send: @escaping (AppAction) -> Void) {
        self.habits = habits
        self.sidebar = sidebar
        self.selected = selected
        self.send = send
    }

    public var body: some View {
        content.navigationTitle(Text("Habits", bundle: .module))
    }

    @ViewBuilder private var content: some View {
        if habits.isEmpty && !sidebar {
            EmptyHabits(send: send)
        } else if sidebar {
            List(selection: Binding(get: { selected }, set: { id in if let id { send(.open(id: id)) } })) {
                Section {
                    ForEach(habits) { habit in
                        HabitRow(habit: habit, send: send).tag(habit.id)
                    }
                } header: {
                    Text("Today", bundle: .module)
                }
            }
        } else {
            #if !os(macOS)
            List {
                Section {
                    ForEach(habits) { habit in
                        NavigationLink(value: Route.detail(habit.id)) { HabitRow(habit: habit, send: send) }
                    }
                } header: {
                    Text("Today", bundle: .module)
                } footer: {
                    Text("Tap the circle when you’ve done a habit today.", bundle: .module)
                }
            }
            .listStyle(.insetGrouped)
            #endif
        }
    }
}

/// The empty state, with its one action.
struct EmptyHabits: View {
    let send: (AppAction) -> Void

    var body: some View {
        ContentUnavailableView {
            Label { Text("No Habits Yet", bundle: .module).semantic(HabitID.empty) } icon: { Image(systemName: "flame") }
        } description: {
            Text("Pick something small you want to do most days. Streaks start tomorrow.", bundle: .module)
        } actions: {
            Button { send(.compose) } label: { Text("New Habit", bundle: .module) }
                .buttonStyle(.borderedProminent)
        }
    }
}

/// The habit's symbol on its colour, rounded as an app icon is.
struct HabitBadge: View {
    let symbol: String
    let color: HabitColor
    var size: CGFloat = 32

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.color.gradient, in: RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// One habit as a row: badge, name, streak, and today's check.
struct HabitRow: View {
    let habit: Habit
    let send: (AppAction) -> Void
    #if os(macOS)
    private let checkSize: CGFloat = 24
    #else
    private let checkSize: CGFloat = 44
    #endif

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                // At the largest sizes the name gets the whole width.
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.s) {
                    HStack {
                        HabitBadge(symbol: habit.symbol, color: habit.color)
                        Spacer(minLength: DesignTokens.Spacing.s)
                        check
                    }
                    name
                    streak
                }
            } else {
                HStack(spacing: DesignTokens.Spacing.m) {
                    HabitBadge(symbol: habit.symbol, color: habit.color)
                    VStack(alignment: .leading, spacing: 2) {
                        name
                        streak
                    }
                    Spacer(minLength: DesignTokens.Spacing.s)
                    check
                }
            }
        }
        .accessibilityValue(Text(habit.doneToday ? "Done today" : "Not done today", bundle: .module))
    }

    private var name: some View {
        Text(verbatim: habit.name)
            #if os(macOS)
            .lineLimit(2)
            #endif
            .fixedSize(horizontal: false, vertical: true)
            .semantic(habit.id)
    }

    private var streak: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .foregroundStyle(habit.currentStreak > 0 ? habit.color.color : Color.secondary)
            Text("\(habit.currentStreak) days", bundle: .module)
                .fixedSize()
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }

    private var check: some View {
        Button { send(.toggleToday(id: habit.id)) } label: {
            Image(systemName: habit.doneToday ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(habit.doneToday ? habit.color.color : Color.secondary)
                .frame(minWidth: checkSize, minHeight: checkSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(habit.doneToday ? "Done today" : "Mark done today", bundle: .module))
        .semantic(HabitID.check(habit.id))
    }
}

/// One habit, opened: its stats, the last eight weeks, and today's check.
public struct HabitDetail: View {
    let habit: Habit
    let send: (AppAction) -> Void

    public init(habit: Habit, send: @escaping (AppAction) -> Void) {
        self.habit = habit
        self.send = send
    }

    public var body: some View {
        content
            .navigationTitle(Text(verbatim: habit.name))
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    private var stats: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: DesignTokens.Spacing.m))
        return layout {
            Stat(value: "\(habit.currentStreak)", caption: Text("Current streak", bundle: .module), id: HabitID.current)
            Stat(value: "\(habit.bestStreak)", caption: Text("Best streak", bundle: .module), id: HabitID.best)
            Stat(value: "\(habit.completion)%", caption: Text("Completion", bundle: .module), id: HabitID.completion)
        }
    }

    private var toggle: some View {
        Button { send(.toggleToday(id: habit.id)) } label: {
            Label {
                Text(habit.doneToday ? "Done today" : "Mark done today", bundle: .module)
            } icon: {
                Image(systemName: habit.doneToday ? "checkmark.circle.fill" : "circle")
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(habit.color.color)
        .controlSize(.large)
        .semantic(HabitID.toggle)
    }

    private var target: some View {
        Text("Goal: \(habit.target) of 7 days a week", bundle: .module)
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }

    #if os(macOS)
    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.l) {
                HStack(spacing: DesignTokens.Spacing.m) {
                    HabitBadge(symbol: habit.symbol, color: habit.color, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: habit.name).font(.title2.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)
                            .semantic(HabitID.detailTitle)
                        target
                    }
                    Spacer()
                    toggle.fixedSize()
                }
                stats
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.s) {
                    Text("Last 8 weeks", bundle: .module).font(.headline)
                    WeeksGrid(habit: habit)
                }
            }
            .padding(DesignTokens.Spacing.l)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }
    #else
    private var content: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.m) {
                    HStack(spacing: DesignTokens.Spacing.m) {
                        HabitBadge(symbol: habit.symbol, color: habit.color, size: 44)
                        target
                    }
                    stats
                }
                .padding(.vertical, DesignTokens.Spacing.xs)
            }
            Section {
                WeeksGrid(habit: habit)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DesignTokens.Spacing.xs)
            } header: {
                Text("Last 8 weeks", bundle: .module)
            }
            Section {
                toggle
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
        .listStyle(.insetGrouped)
        .navigationBarTitleDisplayMode(.inline)
    }
    #endif
}

/// One figure and what it counts.
struct Stat: View {
    let value: String
    let caption: Text
    let id: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value)
                .font(.title.weight(.semibold).monospacedDigit())
                .fixedSize()
            caption
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .semantic(id)
    }
}

/// The last eight weeks, a column a week, Monday on top; today is the last
/// column's first day (the sample's today is a Monday).
struct WeeksGrid: View {
    let habit: Habit
    @Environment(\.locale) private var locale

    private let weeks = 8
    #if os(macOS)
    private let side: CGFloat = 28
    #else
    private let side: CGFloat = 30
    #endif
    /// Today's row: Monday.
    private let todayRow = 0

    var body: some View {
        HStack(alignment: .top, spacing: 5) {
            VStack(alignment: .trailing, spacing: 5) {
                ForEach(0..<7, id: \.self) { row in
                    Text(verbatim: dayInitial(row))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(height: side)
                }
            }
            .accessibilityHidden(true)
            ForEach(0..<weeks, id: \.self) { column in
                VStack(spacing: 5) {
                    ForEach(0..<7, id: \.self) { row in cell(column: column, row: row) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Last 8 weeks", bundle: .module))
        .accessibilityValue(Text("\(habit.done.filter { $0 < 56 }.count) days done", bundle: .module))
        .semantic(HabitID.grid)
    }

    /// How many days before today the cell is; negative is still to come.
    private func daysAgo(column: Int, row: Int) -> Int {
        (weeks - 1 - column) * 7 + todayRow - row
    }

    @ViewBuilder private func cell(column: Int, row: Int) -> some View {
        let ago = daysAgo(column: column, row: row)
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        if ago < 0 {
            shape.strokeBorder(Color.secondary.opacity(0.15), lineWidth: 1).frame(width: side, height: side)
        } else if habit.done.contains(ago) {
            shape.fill(habit.color.color).frame(width: side, height: side)
                .overlay { if ago == 0 { shape.strokeBorder(Color.primary.opacity(0.6), lineWidth: 1.5) } }
        } else {
            shape.fill(Color.secondary.opacity(0.18)).frame(width: side, height: side)
                .overlay { if ago == 0 { shape.strokeBorder(Color.primary.opacity(0.6), lineWidth: 1.5) } }
        }
    }

    private func dayInitial(_ row: Int) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        // Row 0 is Monday; the symbols start on Sunday.
        return symbols[(row + 1) % 7]
    }
}

/// The new-habit form, in a sheet: name, symbol, colour, days a week.
struct NewHabitForm: View {
    #if os(macOS)
    static let optionHeight: CGFloat = 32
    #else
    static let optionHeight: CGFloat = 44
    #endif
    let draft: Draft
    let missing: String?
    let send: (AppAction) -> Void

    var body: some View {
        #if os(macOS)
        VStack(alignment: .leading, spacing: 0) {
            Text("New Habit", bundle: .module)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
                .semantic(HabitID.formTitle)
                .padding(.horizontal, DesignTokens.Spacing.l)
                .padding(.top, DesignTokens.Spacing.m)
            form.formStyle(.grouped)
        }
        .frame(width: 440)
        .toolbar { actions }
        #else
        NavigationStack {
            form
                .navigationTitle(Text("New Habit", bundle: .module))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { actions }
        }
        #endif
    }

    @ToolbarContentBuilder private var actions: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button { send(.cancel) } label: { Text("Cancel", bundle: .module) }
                .semantic(HabitID.cancel)
        }
        ToolbarItem(placement: .confirmationAction) {
            Button { send(.save) } label: { Text("Add", bundle: .module) }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .semantic(HabitID.save)
        }
    }

    private var form: some View {
        Form {
            Section {
                TextField(text: Binding(get: { draft.name }, set: { send(.editName(text: $0)) })) {
                    Text("Name", bundle: .module)
                }
                .accessibilityLabel(Text("Name", bundle: .module))
                .focusable(HabitID.nameField)
                .onSubmit { send(.save) }
                if missing == HabitID.nameField {
                    Text("Give the habit a name.", bundle: .module)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .semantic(HabitID.missing)
                }
            }
            Section {
                symbols
            } header: {
                Text("Symbol", bundle: .module)
            }
            Section {
                colors
            } header: {
                Text("Colour", bundle: .module)
            }
            Section {
                target
            } header: {
                Text("Goal", bundle: .module)
            }
        }
    }

    private var symbols: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(HabitSymbols.all, id: \.self) { symbol in
                let chosen = symbol == draft.symbol
                Button { send(.pickSymbol(symbol)) } label: {
                    Image(systemName: symbol)
                        .font(.title3)
                        .frame(maxWidth: .infinity, minHeight: NewHabitForm.optionHeight)
                        .foregroundStyle(chosen ? Color.white : Color.primary)
                        .background(chosen ? draft.color.color : Color.secondary.opacity(0.12),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(LocalizedStringKey(HabitSymbols.names[symbol] ?? symbol), bundle: .module))
                .accessibilityAddTraits(chosen ? .isSelected : [])
                .semantic(HabitID.symbol(symbol))
            }
        }
        .padding(.vertical, 4)
    }

    private var colors: some View {
        HStack(spacing: 0) {
            ForEach(HabitColor.allCases, id: \.self) { color in
                let chosen = color == draft.color
                Button { send(.pickColor(color)) } label: {
                    Circle()
                        .fill(color.color)
                        .frame(width: 28, height: 28)
                        .overlay { if chosen { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white) } }
                        .padding(4)
                        .overlay { if chosen { Circle().strokeBorder(color.color, lineWidth: 2) } }
                        .frame(maxWidth: .infinity, minHeight: NewHabitForm.optionHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(LocalizedStringKey(color.rawValue.capitalized), bundle: .module))
                .accessibilityAddTraits(chosen ? .isSelected : [])
                .semantic(HabitID.color(color))
            }
        }
    }

    #if os(macOS)
    private var target: some View {
        Stepper(value: Binding(get: { draft.target }, set: { send(.setTarget($0)) }), in: 1...7) {
            Text("\(draft.target) days a week", bundle: .module)
        }
        .semantic(HabitID.target)
    }
    #else
    /// A − and a + beside the value: a Stepper in a Form ends the iOS host's
    /// app (ADR 0021).
    private var target: some View {
        HStack {
            Text("\(draft.target) days a week", bundle: .module)
            Spacer()
            Button { send(.setTarget(draft.target - 1)) } label: {
                Image(systemName: "minus").frame(width: 36, height: 30)
            }
            .accessibilityLabel(Text("Fewer days", bundle: .module))
            .disabled(draft.target <= 1)
            Button { send(.setTarget(draft.target + 1)) } label: {
                Image(systemName: "plus").frame(width: 36, height: 30)
            }
            .accessibilityLabel(Text("More days", bundle: .module))
            .disabled(draft.target >= 7)
        }
        .buttonStyle(.bordered)
        .semantic(HabitID.target)
    }
    #endif
}


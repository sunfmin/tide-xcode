import SwiftUI
import TideScene

/// The four answers every capability module's dependency has a fixture for
/// (`tide-xcode help modules`): each module's flow has one scenario on each,
/// `<module>-<fixture>`, which the host and `swift test` run.
public enum FixtureCase: String, Codable, CaseIterable, Sendable {
    /// The dependency does what was asked.
    case success
    /// The user backs out before it answers: nothing changes.
    case cancellation
    /// The user, the system or the service refuses.
    case denial
    /// It fails once, then a retry succeeds.
    case recovery
}

/// A module's fixtures: one value for each `FixtureCase`, which the
/// compiler holds every module to.
public protocol CapabilityFixtures {
    static var success: Self { get }
    static var cancellation: Self { get }
    static var denial: Self { get }
    static var recovery: Self { get }
}

extension CapabilityFixtures {
    public static func of(_ fixture: FixtureCase) -> Self {
        switch fixture {
        case .success: return success
        case .cancellation: return cancellation
        case .denial: return denial
        case .recovery: return recovery
        }
    }
}

extension Array {
    /// A fixture's next answer: the first, taken while others follow it;
    /// the last again once the others are used; `fallback` when none.
    mutating func nextAnswer(or fallback: Element) -> Element {
        count > 1 ? removeFirst() : (first ?? fallback)
    }
}

/// A capability module's screen, drawn from what its flow shows
/// (`Prototype.semantics`), so it never shows what a scenario cannot name.
/// By role: the `title` is the bar's of the stack the app shows it in, or
/// the Mac window's, never a row; a `banner` is a sentence; a `button` is an
/// action and a `choice` one of several equal ones, each reporting its
/// semantic ID through `tap`; a `row` is an item of a list; a `field` is
/// `field`. Choices, rows and a field are a Form's; sentences and actions
/// alone are centred under `symbol`, as the list draws its own states.
public struct CapabilityScreen: View {
    let items: [SemanticItem]
    let symbol: String?
    /// What a `field` item edits.
    let field: (prompt: LocalizedStringKey, text: Binding<String>)?
    let tap: (String) -> Void

    public init(
        _ items: [SemanticItem], symbol: String? = nil, field: (prompt: LocalizedStringKey, text: Binding<String>)? = nil,
        tap: @escaping (String) -> Void
    ) {
        self.items = items
        self.symbol = symbol
        self.field = field
        self.tap = tap
    }

    public var body: some View {
        Group {
            if listed.isEmpty { status } else { form }
        }
        .navigationTitle(role("title").first.map(words) ?? Text(verbatim: ""))
        .tint(DesignTokens.Colors.accent)
    }

    private var listed: [SemanticItem] { items.filter { ["field", "choice", "row"].contains($0.role) } }
    private func role(_ role: String) -> [SemanticItem] { items.filter { $0.role == role } }
    private func words(_ item: SemanticItem) -> Text { Text(LocalizedStringKey(item.label), bundle: .module) }

    /// The sentences, the first in the primary color and the rest quiet,
    /// over the actions, the first prominent.
    private var status: some View {
        ContentUnavailableView {
            if let symbol {
                Label { EmptyView() } icon: { Image(systemName: symbol).accessibilityHidden(true) }
            }
        } description: {
            VStack(spacing: DesignTokens.Spacing.xs) { sentences }.font(DesignTokens.Fonts.body)
        } actions: {
            ForEach(role("button"), id: \.id) { item in
                if item.id == role("button").first?.id {
                    button(item).buttonStyle(.borderedProminent).tint(DesignTokens.Colors.accentFill)
                } else {
                    button(item).buttonStyle(.bordered)
                }
            }
            #if !os(macOS)
            .controlSize(.large)
            #endif
        }
        #if !os(macOS)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemGroupedBackground))
        #endif
    }

    /// The sentences over the list, the actions under its box: on the Mac
    /// beneath it, the first at the trailing end; elsewhere rows of their own.
    private var form: some View {
        Form {
            Section {
                ForEach(listed, id: \.id) { item in
                    switch item.role {
                    case "field": draft(item)
                    case "choice": button(item)
                    default: words(item).semantic(item.id)
                    }
                }
            } header: {
                if !role("banner").isEmpty {
                    VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) { sentences }
                        .font(DesignTokens.Fonts.body)
                        .textCase(nil)
                }
            } footer: {
                #if os(macOS)
                HStack {
                    Spacer()
                    ForEach(role("button").reversed(), id: \.id, content: button)
                }
                #endif
            }
            #if !os(macOS)
            if !role("button").isEmpty {
                Section { ForEach(role("button"), id: \.id, content: button) }
            }
            #endif
        }
        .formStyle(.grouped)
    }

    private var sentences: some View {
        ForEach(role("banner"), id: \.id) { item in
            words(item)
                .foregroundStyle(item.id == role("banner").first?.id ? DesignTokens.Colors.textPrimary : DesignTokens.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .semantic(item.id)
        }
    }

    private func button(_ item: SemanticItem) -> some View {
        Button { tap(item.id) } label: { words(item) }.semantic(item.id)
    }

    @ViewBuilder private func draft(_ item: SemanticItem) -> some View {
        if let field {
            #if os(macOS)
            TextField(text: field.text, prompt: Text(field.prompt, bundle: .module), axis: .vertical) {
                Text(field.prompt, bundle: .module)
            }
            .labelsHidden()
            .accessibilityLabel(Text(field.prompt, bundle: .module))
            .lineLimit(4...)
            .semantic(item.id)
            #else
            // Its name over it, which stays once it is written, where a
            // prompt goes; no prompt, which would say the name twice.
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                Text(field.prompt, bundle: .module)
                    .font(DesignTokens.Fonts.caption)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                TextField(text: field.text, axis: .vertical) { Text(field.prompt, bundle: .module) }
                    .accessibilityLabel(Text(field.prompt, bundle: .module))
                    .lineLimit(4...)
                    .semantic(item.id)
            }
            #endif
        }
    }
}

/// A value the project reads from its environment, never from its files:
/// real credentials and endpoints stay out of the project and its fixtures
/// (`tide-xcode help modules`). It reads the process environment, then the
/// app's Info.plist, where a build setting can carry it.
public enum LiveConfiguration {
    public static func value(_ name: String) -> String? {
        if let value = ProcessInfo.processInfo.environment[name], !value.isEmpty { return value }
        if let value = Bundle.main.object(forInfoDictionaryKey: name) as? String, !value.isEmpty { return value }
        return nil
    }
}

/// The old name of `LiveConfiguration`, for the project's own code that still
/// calls `Configuration.value`. A constant, since a type or a typealias of
/// this name hides the `Configuration` SwiftUI's style protocols declare.
@available(*, deprecated, renamed: "LiveConfiguration")
public let Configuration = LiveConfiguration.self

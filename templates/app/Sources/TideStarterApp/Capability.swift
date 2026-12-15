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
/// (`Prototype.semantics`): a `title`, `banner`s and `row`s as text, and a
/// `button` that reports its semantic ID through `tap`. The views and the
/// tests read one list, so a screen never shows what a scenario cannot name.
public struct CapabilityScreen: View {
    let items: [SemanticItem]
    let tap: (String) -> Void

    public init(_ items: [SemanticItem], tap: @escaping (String) -> Void) {
        self.items = items
        self.tap = tap
    }

    public var body: some View {
        Form {
            ForEach(items, id: \.id) { item in
                switch item.role {
                case "title":
                    Text(LocalizedStringKey(item.label), bundle: .module)
                        .font(DesignTokens.Fonts.title)
                        .semantic(item.id)
                case "button":
                    Button { tap(item.id) } label: {
                        Text(LocalizedStringKey(item.label), bundle: .module).font(DesignTokens.Fonts.button)
                    }
                    .frame(minHeight: DesignTokens.Controls.minimumTarget)
                    .semantic(item.id)
                default:
                    Text(LocalizedStringKey(item.label), bundle: .module)
                        .font(item.role == "banner" ? DesignTokens.Fonts.button : DesignTokens.Fonts.body)
                        .foregroundStyle(item.role == "banner" ? DesignTokens.Colors.textSecondary : DesignTokens.Colors.textPrimary)
                        .semantic(item.id)
                }
            }
        }
        .formStyle(.grouped)
        .background(DesignTokens.Colors.surfaceBase)
        .tint(DesignTokens.Colors.accent)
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

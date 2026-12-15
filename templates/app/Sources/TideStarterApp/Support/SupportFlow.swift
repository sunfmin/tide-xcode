import SwiftUI
import TideScene

/// Writing to support: the message, diagnostics only with consent, and a
/// draft kept until it is sent.
public enum SupportFlow: Prototype {
    public struct State: Codable, Equatable {
        public enum Phase: Codable, Equatable {
            case writing
            case sending(Feedback)
            case sent(ticket: String, Feedback)
            case closed
            case failed(String)
        }

        public var draft: String
        public var phase: Phase

        public init(draft: String = "", phase: Phase = .writing) {
            self.draft = draft
            self.phase = phase
        }
    }

    public enum Action: Codable, Equatable {
        case edit(String)
        case send
        case close
        case answered(SupportOutcome)
    }

    public static let name = "Support"

    public static func screen(of state: State) -> String { "support" }

    public static func reduce(_ state: inout State, _ action: Action, _ world: inout World<Action, SupportFixtures>) {
        switch action {
        case .edit(let text):
            state.draft = text
        case .send:
            let message = state.draft.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !message.isEmpty else { return }
            let feedback = Feedback(message: message, consent: world.fixtures.consent, diagnostics: world.fixtures.diagnostics)
            state.phase = .sending(feedback)
            world.schedule(.answered(world.fixtures.next()), after: world.fixtures.latency)
        case .close:
            state.phase = .closed
        case .answered(let outcome):
            guard case .sending(let feedback) = state.phase else { return }
            switch outcome {
            case .sent(let ticket):
                state.phase = .sent(ticket: ticket, feedback)
                state.draft = ""
            case .failed(let reason):
                state.phase = .failed(reason)
            }
        }
    }

    public static func semantics(of state: State) -> [SemanticItem] {
        var shown = [SemanticItem(SupportID.title, role: "title", label: "Contact Support")]
        switch state.phase {
        case .writing, .failed:
            if case .failed(let reason) = state.phase {
                shown.append(SemanticItem(SupportID.failure, role: "banner", label: reason))
            }
            shown.append(SemanticItem(SupportID.draft, role: "field", label: state.draft.isEmpty ? "Your message" : state.draft))
            shown.append(SemanticItem(SupportID.send, role: "button", label: "Send"))
            shown.append(SemanticItem(SupportID.close, role: "button", label: "Cancel"))
        case .sending:
            shown.append(SemanticItem(SupportID.sending, role: "banner", label: "Sending"))
        case .sent(let ticket, let feedback):
            shown.append(SemanticItem(SupportID.sent, role: "banner", label: "Sent. Your reference is \(ticket)."))
            if feedback.diagnostics != nil {
                shown.append(SemanticItem(SupportID.diagnostics, role: "banner", label: "App and system versions were attached."))
            }
        case .closed:
            shown.append(SemanticItem(SupportID.closed, role: "banner", label: "Nothing was sent."))
        }
        return shown
    }

    @MainActor
    public static func view(_ state: State, send: @escaping (Action) -> Void) -> some View {
        SupportScreen(state: state, send: send)
    }

    static let message = Action.edit("The list does not refresh after I add an item.")

    public static let scenarios: [Scenario<SupportFlow>] = [
        Scenario(
            "support-success", "Sends a message with diagnostics", state: State(), fixtures: .success,
            steps: [.send(message), .send(.send), .advance(300)],
            expect: [.shows(SupportID.sent), .shows(SupportID.diagnostics)]
        ),
        Scenario(
            "support-cancellation", "Closes the form: nothing is sent", state: State(), fixtures: .cancellation,
            steps: [.send(message), .send(.close), .advance(300)],
            expect: [.shows(SupportID.closed), .hides(SupportID.sent)]
        ),
        Scenario(
            "support-denial", "Diagnostics refused: the message goes without them", state: State(), fixtures: .denial,
            steps: [.send(message), .send(.send), .advance(300)],
            expect: [.shows(SupportID.sent), .hides(SupportID.diagnostics)]
        ),
        Scenario(
            "support-recovery", "Offline: the draft is kept and sent on retry", state: State(), fixtures: .recovery,
            steps: [.send(message), .send(.send), .advance(300), .send(.send), .advance(300)],
            expect: [.shows(SupportID.sent), .hides(SupportID.failure)]
        ),
    ]
}

/// The support form: the shared capability screen with a text editor.
struct SupportScreen: View {
    let state: SupportFlow.State
    let send: (SupportFlow.Action) -> Void

    var body: some View {
        let items = SupportFlow.semantics(of: state)
        VStack(spacing: 0) {
            if items.contains(where: { $0.id == SupportID.draft }) {
                TextField(text: Binding(get: { state.draft }, set: { send(.edit($0)) }), axis: .vertical) {
                    Text("Your message", bundle: .module)
                }
                .accessibilityLabel(Text("Your message", bundle: .module))
                .lineLimit(4...)
                .textFieldStyle(.roundedBorder)
                .padding(DesignTokens.Spacing.m)
                .semantic(SupportID.draft)
            }
            CapabilityScreen(items.filter { $0.id != SupportID.draft }) { id in
                switch id {
                case SupportID.send: send(.send)
                case SupportID.close: send(.close)
                default: break
                }
            }
        }
    }
}

/// The support screen's semantic IDs.
public enum SupportID {
    public static let title = "support.title"
    public static let draft = "support.draft"
    public static let send = "support.send"
    public static let close = "support.close"
    public static let sending = "support.sending"
    public static let sent = "support.sent"
    public static let diagnostics = "support.diagnostics"
    public static let closed = "support.closed"
    public static let failure = "support.failure"
}

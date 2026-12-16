import SwiftUI
import TideScene

/// The store: products, a purchase for the signed-in account, restore, and
/// the entitlement they leave. It needs an account (the account module).
public enum PurchaseFlow: Prototype {
    public struct State: Codable, Equatable {
        public enum Phase: Codable, Equatable {
            case browsing
            case purchasing(String)
            case restoring
            case cancelled
            case pending
            case notAllowed
            case failed(String, reason: String)
        }

        public var account: Account?
        public var products: [StoreProduct]
        public var entitlement: Entitlement
        public var phase: Phase

        public init(account: Account?, products: [StoreProduct] = PurchaseFixtures.catalog, entitlement: Entitlement = .none, phase: Phase = .browsing) {
            self.account = account
            self.products = products
            self.entitlement = entitlement
            self.phase = phase
        }
    }

    public enum Action: Codable, Equatable {
        case buy(String)
        case answered(PurchaseOutcome)
        case restore
        case retry
        /// Opens the app's sign-in: the app's shell does, as it is the
        /// account module's screen.
        case signIn
    }

    public static let name = "Purchase"

    public static func screen(of state: State) -> String { "store" }

    public static func reduce(_ state: inout State, _ action: Action, _ world: inout World<Action, PurchaseFixtures>) {
        switch action {
        case .buy(let id):
            guard state.account != nil else { return }
            state.phase = .purchasing(id)
            world.schedule(.answered(world.fixtures.nextPurchase()), after: world.fixtures.latency)
        case .restore:
            state.phase = .restoring
            world.schedule(.answered(.purchased(world.fixtures.restored)), after: world.fixtures.latency)
        case .answered(let outcome):
            let buying: String? = if case .purchasing(let id) = state.phase { id } else { nil }
            switch outcome {
            case .purchased(let entitlement):
                state.entitlement = entitlement
                state.phase = .browsing
            case .cancelled: state.phase = .cancelled
            case .pending: state.phase = .pending
            case .notAllowed: state.phase = .notAllowed
            case .failed(let reason): state.phase = .failed(buying ?? "", reason: reason)
            }
        case .retry:
            if case .failed(let id, _) = state.phase, !id.isEmpty { reduce(&state, .buy(id), &world) }
        case .signIn:
            break
        }
    }

    public static func semantics(of state: State) -> [SemanticItem] {
        var shown = [SemanticItem(PurchaseID.title, role: "title", label: "Pro")]
        guard state.account != nil else {
            shown.append(SemanticItem(PurchaseID.needsAccount, role: "banner", label: "Sign in to buy or restore purchases."))
            shown.append(SemanticItem(PurchaseID.signIn, role: "button", label: "Sign In"))
            return shown
        }
        if state.entitlement.unlocks {
            shown.append(SemanticItem(PurchaseID.entitled, role: "banner", label: "Pro is unlocked."))
        }
        switch state.phase {
        case .purchasing, .restoring:
            shown.append(SemanticItem(PurchaseID.working, role: "banner", label: "Contacting the App Store"))
            return shown
        case .cancelled: shown.append(SemanticItem(PurchaseID.cancelled, role: "banner", label: "The purchase was cancelled."))
        case .pending: shown.append(SemanticItem(PurchaseID.pending, role: "banner", label: "The purchase is waiting for approval."))
        case .notAllowed: shown.append(SemanticItem(PurchaseID.notAllowed, role: "banner", label: "Purchases are turned off on this device."))
        case .failed(_, let reason):
            shown.append(SemanticItem(PurchaseID.failure, role: "banner", label: reason))
            shown.append(SemanticItem(PurchaseID.retry, role: "button", label: "Try Again"))
        case .browsing: break
        }
        if !state.entitlement.unlocks {
            shown += state.products.map { SemanticItem("\(PurchaseID.buy).\($0.id)", role: "choice", label: "\($0.displayName), \($0.displayPrice)") }
        }
        shown.append(SemanticItem(PurchaseID.restore, role: "button", label: "Restore Purchases"))
        return shown
    }

    @MainActor
    public static func view(_ state: State, send: @escaping (Action) -> Void) -> some View {
        CapabilityScreen(semantics(of: state), symbol: "bag") { id in
            switch id {
            case PurchaseID.restore: send(.restore)
            case PurchaseID.retry: send(.retry)
            case PurchaseID.signIn: send(.signIn)
            default:
                if id.hasPrefix("\(PurchaseID.buy).") { send(.buy(String(id.dropFirst(PurchaseID.buy.count + 1)))) }
            }
        }
    }

    static let signedIn = State(account: AccountFixtures.appleAccount)

    public static let scenarios: [Scenario<PurchaseFlow>] = [
        Scenario(
            "purchase-success", "Buys Pro for life", state: signedIn, fixtures: .success,
            steps: [.send(.buy("pro.lifetime")), .advance(400)],
            expect: [.screen("store"), .shows(PurchaseID.entitled), .hides("\(PurchaseID.buy).pro.lifetime")]
        ),
        Scenario(
            "purchase-cancellation", "Cancels the App Store sheet", state: signedIn, fixtures: .cancellation,
            steps: [.send(.buy("pro.lifetime")), .advance(400)],
            expect: [.shows(PurchaseID.cancelled), .hides(PurchaseID.entitled)]
        ),
        Scenario(
            "purchase-denial", "Purchases are turned off on the device", state: signedIn, fixtures: .denial,
            steps: [.send(.buy("pro.monthly")), .advance(400)],
            expect: [.shows(PurchaseID.notAllowed), .hides(PurchaseID.entitled)]
        ),
        Scenario(
            "purchase-recovery", "Fails to reach the App Store, then buys on retry", state: signedIn, fixtures: .recovery,
            steps: [.send(.buy("pro.lifetime")), .advance(400), .send(.retry), .advance(400)],
            expect: [.shows(PurchaseID.entitled), .hides(PurchaseID.failure)]
        ),
        Scenario(
            "purchase-pending", "Ask to Buy waits for approval", state: signedIn, fixtures: .pending,
            steps: [.send(.buy("pro.monthly")), .advance(400)],
            expect: [.shows(PurchaseID.pending), .hides(PurchaseID.entitled)]
        ),
        Scenario(
            "purchase-restore", "Restores a purchase made on another device", state: signedIn, fixtures: .success,
            steps: [.send(.restore), .advance(400)],
            expect: [.shows(PurchaseID.entitled)]
        ),
        Scenario(
            "purchase-signed-out", "Asks to sign in before buying", state: State(account: nil), fixtures: .success,
            steps: [.send(.buy("pro.lifetime")), .advance(400)],
            expect: [.shows(PurchaseID.needsAccount), .hides(PurchaseID.entitled)]
        ),
    ]
}

/// The store screen's semantic IDs.
public enum PurchaseID {
    public static let title = "purchase.title"
    public static let needsAccount = "purchase.needs-account"
    public static let signIn = "purchase.sign-in"
    public static let entitled = "purchase.entitled"
    public static let working = "purchase.working"
    public static let cancelled = "purchase.cancelled"
    public static let pending = "purchase.pending"
    public static let notAllowed = "purchase.not-allowed"
    public static let failure = "purchase.failure"
    public static let retry = "purchase.retry"
    public static let buy = "purchase.buy"
    public static let restore = "purchase.restore"
}

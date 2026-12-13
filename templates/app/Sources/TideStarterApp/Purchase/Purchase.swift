import CryptoKit
import Foundation
import StoreKit

/// A product the app sells, as the App Store (or the StoreKit configuration
/// file `StoreKit/Products.storekit`) declares it.
public struct StoreProduct: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case nonConsumable
        case autoRenewable
    }

    public var id: String
    public var displayName: String
    public var displayPrice: String
    public var kind: Kind

    public init(id: String, displayName: String, displayPrice: String, kind: Kind) {
        self.id = id
        self.displayName = displayName
        self.displayPrice = displayPrice
        self.kind = kind
    }
}

/// What the user is entitled to.
public enum Entitlement: Codable, Equatable, Sendable {
    case none
    case active(productID: String, expires: Date?)
    case expired(productID: String)
    /// Refunded or revoked by the App Store.
    case revoked(productID: String)

    /// The entitlement a transaction grants at `now`.
    public static func of(productID: String, expires: Date?, revoked: Date?, now: Date) -> Entitlement {
        if revoked != nil { return .revoked(productID: productID) }
        if let expires, expires <= now { return .expired(productID: productID) }
        return .active(productID: productID, expires: expires)
    }

    public var unlocks: Bool {
        if case .active = self { return true }
        return false
    }
}

/// What a purchase answers.
public enum PurchaseOutcome: Codable, Equatable, Sendable {
    case purchased(Entitlement)
    case cancelled
    /// Waiting on someone else's approval (Ask to Buy) or the bank.
    case pending
    /// The device does not allow purchases (Screen Time, a managed device).
    case notAllowed
    case failed(String)
}

/// The products the app sells, by ID: what `StoreKit/Products.storekit`
/// declares, held to it by a test.
public enum PurchaseCatalog {
    public static let productIDs = ["pro.monthly", "pro.lifetime"]
}

/// StoreKit behind one interface: the module's replaceable dependency.
public protocol PurchaseClient: Sendable {
    func products() async throws -> [StoreProduct]
    /// Buys `productID` for the signed-in `account`: the purchase carries
    /// the account's token, so the app's server ties it to the account.
    func purchase(_ productID: String, for account: Account) async -> PurchaseOutcome
    /// Syncs with the App Store, then answers the current entitlement.
    func restore() async -> PurchaseOutcome
    func entitlement() async -> Entitlement
}

extension Account {
    /// The account as StoreKit's `appAccountToken`: a UUID derived from its
    /// ID, the same on every device.
    public var purchaseToken: UUID {
        let bytes = Array(SHA256.hash(data: Data("\(provider.rawValue):\(id)".utf8)))
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }
}

/// The live client: StoreKit 2.
/// Apple: https://developer.apple.com/documentation/storekit/in-app-purchase
public struct LivePurchaseClient: PurchaseClient {
    public init() {}

    public func products() async throws -> [StoreProduct] {
        try await Product.products(for: PurchaseCatalog.productIDs)
            .map { StoreProduct(id: $0.id, displayName: $0.displayName, displayPrice: $0.displayPrice, kind: $0.type == .autoRenewable ? .autoRenewable : .nonConsumable) }
            .sorted { $0.id < $1.id }
    }

    public func purchase(_ productID: String, for account: Account) async -> PurchaseOutcome {
        guard AppStore.canMakePayments else { return .notAllowed }
        do {
            guard let product = try await Product.products(for: [productID]).first else {
                return .failed("The App Store has no product \(productID).")
            }
            switch try await product.purchase(options: [.appAccountToken(account.purchaseToken)]) {
            case .success(.verified(let transaction)):
                await transaction.finish()
                return .purchased(Self.entitlement(of: transaction))
            case .success(.unverified(_, let error)):
                return .failed("The purchase could not be verified: \(error.localizedDescription)")
            case .userCancelled:
                return .cancelled
            case .pending:
                return .pending
            @unknown default:
                return .failed("StoreKit answered a purchase result this app does not know.")
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    public func restore() async -> PurchaseOutcome {
        do {
            try await AppStore.sync()
        } catch StoreKitError.userCancelled {
            return .cancelled
        } catch {
            return .failed(error.localizedDescription)
        }
        return .purchased(await entitlement())
    }

    public func entitlement() async -> Entitlement {
        var found = Entitlement.none
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result {
                let entitlement = Self.entitlement(of: transaction)
                if entitlement.unlocks { return entitlement }
                found = entitlement
            }
        }
        return found
    }

    /// Finishes each transaction that arrives outside a purchase (a renewal,
    /// Ask to Buy approved, a purchase on another device): start it at
    /// launch and keep it for the app's life.
    public static func listenForUpdates() -> Task<Void, Never> {
        Task.detached {
            for await update in Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
            }
        }
    }

    static func entitlement(of transaction: Transaction) -> Entitlement {
        .of(productID: transaction.productID, expires: transaction.expirationDate, revoked: transaction.revocationDate, now: Date())
    }
}

/// StoreKit's fixtures: the products, whether the device allows purchases,
/// what each purchase answers in turn, and what a restore finds.
public struct PurchaseFixtures: Codable, Equatable, Sendable, CapabilityFixtures {
    public var products: [StoreProduct]
    public var canPay: Bool
    public var purchases: [PurchaseOutcome]
    public var restored: Entitlement
    public var latency: Int

    public init(canPay: Bool = true, purchases: [PurchaseOutcome], restored: Entitlement = .none, latency: Int = 400) {
        self.products = Self.catalog
        self.canPay = canPay
        self.purchases = purchases
        self.restored = restored
        self.latency = latency
    }

    /// As `StoreKit/Products.storekit` declares them.
    public static let catalog = [
        StoreProduct(id: "pro.lifetime", displayName: "Pro for Life", displayPrice: "$19.99", kind: .nonConsumable),
        StoreProduct(id: "pro.monthly", displayName: "Pro Monthly", displayPrice: "$2.99", kind: .autoRenewable),
    ]

    static let lifetime = Entitlement.active(productID: "pro.lifetime", expires: nil)

    public static let success = PurchaseFixtures(purchases: [.purchased(lifetime)], restored: lifetime)
    public static let cancellation = PurchaseFixtures(purchases: [.cancelled])
    public static let denial = PurchaseFixtures(canPay: false, purchases: [.notAllowed])
    public static let recovery = PurchaseFixtures(purchases: [.failed("The App Store could not be reached."), .purchased(lifetime)])
    /// Ask to Buy: the purchase waits for a parent.
    public static let pending = PurchaseFixtures(purchases: [.pending])


    mutating func nextPurchase() -> PurchaseOutcome {
        guard canPay else { return .notAllowed }
        return purchases.nextAnswer(or: .cancelled)
    }
}

/// The client on its fixtures.
public actor FixturePurchaseClient: PurchaseClient {
    public private(set) var fixtures: PurchaseFixtures
    private var current = Entitlement.none

    public init(_ fixtures: PurchaseFixtures) { self.fixtures = fixtures }

    public func products() async throws -> [StoreProduct] { fixtures.products }

    public func purchase(_ productID: String, for account: Account) async -> PurchaseOutcome {
        let outcome = fixtures.nextPurchase()
        if case .purchased(let entitlement) = outcome { current = entitlement }
        return outcome
    }

    public func restore() async -> PurchaseOutcome {
        current = fixtures.restored
        return .purchased(current)
    }

    public func entitlement() async -> Entitlement { current }
}

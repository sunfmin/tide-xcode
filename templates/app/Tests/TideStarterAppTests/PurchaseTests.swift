import Foundation
import XCTest

@testable import TideStarterApp

final class PurchaseTests: XCTestCase {
    func testEveryFixtureHasAScenarioThatPasses() {
        assertCapability(PurchaseFlow.self, module: "purchase", sentences: [
            PurchaseID.needsAccount: PurchaseID.signIn, PurchaseID.entitled: nil, PurchaseID.working: nil,
            PurchaseID.cancelled: nil, PurchaseID.pending: nil, PurchaseID.notAllowed: nil, PurchaseID.failure: PurchaseID.retry,
        ])
    }

    /// The fixtures sell what the StoreKit configuration declares, at its
    /// prices: one catalog, which the StoreKit tests check against StoreKit.
    func testTheFixturesAreTheStoreKitConfiguration() throws {
        let config = try JSONSerialization.jsonObject(with: projectFile("StoreKit/Products.storekit")) as! [String: Any]
        var declared: [String: (String, StoreProduct.Kind)] = [:]
        for product in config["products"] as? [[String: Any]] ?? [] {
            declared[product["productID"] as! String] = (product["displayPrice"] as! String, .nonConsumable)
        }
        for group in config["subscriptionGroups"] as? [[String: Any]] ?? [] {
            for product in group["subscriptions"] as? [[String: Any]] ?? [] {
                declared[product["productID"] as! String] = (product["displayPrice"] as! String, .autoRenewable)
            }
        }
        XCTAssertEqual(Set(declared.keys), Set(PurchaseCatalog.productIDs))
        for product in PurchaseFixtures.catalog {
            let (price, kind) = try XCTUnwrap(declared[product.id], product.id)
            XCTAssertEqual(product.displayPrice, "$\(price)", product.id)
            XCTAssertEqual(product.kind, kind, product.id)
        }
    }

    func testAnEntitlementFollowsItsTransactionsDates() {
        let now = Date(timeIntervalSince1970: 1_000)
        XCTAssertEqual(Entitlement.of(productID: "p", expires: nil, revoked: nil, now: now), .active(productID: "p", expires: nil))
        XCTAssertEqual(Entitlement.of(productID: "p", expires: Date(timeIntervalSince1970: 2_000), revoked: nil, now: now).unlocks, true)
        XCTAssertEqual(Entitlement.of(productID: "p", expires: Date(timeIntervalSince1970: 500), revoked: nil, now: now), .expired(productID: "p"))
        XCTAssertEqual(Entitlement.of(productID: "p", expires: nil, revoked: now, now: now), .revoked(productID: "p"))
    }

    func testAnAccountsPurchaseTokenIsStable() {
        let account = AccountFixtures.appleAccount
        XCTAssertEqual(account.purchaseToken, account.purchaseToken)
        XCTAssertNotEqual(account.purchaseToken, AccountFixtures.chinaAccount.purchaseToken)
    }

    /// Each buy button the screen shows sends the product it names, read
    /// from its semantic ID: what a tap on it buys.
    @MainActor
    func testABuyButtonsTapBuysItsProduct() throws {
        var sent: [PurchaseFlow.Action] = []
        let screen = try XCTUnwrap(PurchaseFlow.view(PurchaseFlow.signedIn) { sent.append($0) } as? CapabilityScreen)
        let buttons = screen.items.filter { $0.id.hasPrefix("\(PurchaseID.buy).") }
        XCTAssertEqual(buttons.count, PurchaseFixtures.catalog.count)
        for button in buttons { screen.tap(button.id) }
        XCTAssertEqual(sent, PurchaseFixtures.catalog.map { .buy($0.id) })
    }

    func testTheFixtureClientRestoresWhatWasBought() async {
        let client = FixturePurchaseClient(.success)
        let before = await client.entitlement()
        XCTAssertEqual(before, .none)
        _ = await client.restore()
        let after = await client.entitlement()
        XCTAssertTrue(after.unlocks)
    }

    func testTheFixtureClientSellsItsFixturesProductsAndEntitlesWhatItBought() async throws {
        var fixtures = PurchaseFixtures.success
        fixtures.products = [PurchaseFixtures.catalog[0]]
        let client = FixturePurchaseClient(fixtures)
        let products = try await client.products()
        XCTAssertEqual(products, [PurchaseFixtures.catalog[0]])
        let bought = await client.purchase(PurchaseFixtures.catalog[0].id, for: AccountFixtures.appleAccount)
        XCTAssertEqual(bought, .purchased(PurchaseFixtures.lifetime))
        let entitlement = await client.entitlement()
        XCTAssertEqual(entitlement, PurchaseFixtures.lifetime)
    }
}

import StoreKit
import StoreKitTest
import TideStarterApp
import XCTest

/// The live client against StoreKit's test environment, on this Mac, from
/// `StoreKit/Products.storekit`: no real purchase, no App Store account.
/// Apple: https://developer.apple.com/documentation/storekittest/sktestsession
final class PurchaseStoreKitTests: XCTestCase {
    var session: SKTestSession!
    let client = LivePurchaseClient()
    let account = Account(id: "001234.storekit-test", provider: .apple)

    override func setUp() async throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Products", withExtension: "storekit"))
        session = try SKTestSession(contentsOf: url)
        session.disableDialogs = true
        session.clearTransactions()
        session.askToBuyEnabled = false
        session.failTransactionsEnabled = false
    }

    func testTheProductsAreTheConfigurationsAndTheFixtures() async throws {
        let products = try await client.products()
        XCTAssertEqual(products.map(\.id), PurchaseFixtures.catalog.map(\.id))
        XCTAssertEqual(products.map(\.kind), PurchaseFixtures.catalog.map(\.kind))
    }

    func testAPurchaseEntitlesAndARestoreFindsIt() async throws {
        let bought = await client.purchase("pro.lifetime", for: account)
        XCTAssertEqual(bought, .purchased(.active(productID: "pro.lifetime", expires: nil)))
        let entitlement = await client.entitlement()
        XCTAssertEqual(entitlement, .active(productID: "pro.lifetime", expires: nil))
    }

    func testASubscriptionIsActiveUntilItExpires() async throws {
        guard case .purchased(.active(let id, let expires)) = await client.purchase("pro.monthly", for: account) else {
            return XCTFail("the subscription was not bought")
        }
        XCTAssertEqual(id, "pro.monthly")
        XCTAssertNotNil(expires)
    }

    func testAskToBuyLeavesThePurchasePending() async throws {
        session.askToBuyEnabled = true
        let outcome = await client.purchase("pro.lifetime", for: account)
        XCTAssertEqual(outcome, .pending)
        let entitlement = await client.entitlement()
        XCTAssertEqual(entitlement, .none)
    }

    func testAFailedTransactionIsDiagnosedAndEntitlesNothing() async throws {
        session.failTransactionsEnabled = true
        session.failureError = .unknown
        guard case .failed = await client.purchase("pro.lifetime", for: account) else {
            return XCTFail("a failed transaction was not answered as failed")
        }
        let entitlement = await client.entitlement()
        XCTAssertEqual(entitlement, .none)
    }

    func testARefundRevokesTheEntitlement() async throws {
        _ = await client.purchase("pro.lifetime", for: account)
        let transaction = try XCTUnwrap(session.allTransactions().first)
        try session.refundTransaction(identifier: UInt(transaction.identifier))
        let entitlement = await client.entitlement()
        XCTAssertFalse(entitlement.unlocks)
    }
}

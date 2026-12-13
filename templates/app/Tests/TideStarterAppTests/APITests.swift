import Foundation
import XCTest

@testable import TideStarterApp

final class APITests: XCTestCase {
    func testEveryFixtureHasAScenarioThatPasses() {
        assertCapability(APIFlow.self, module: "api")
    }

    func testTheGeneratedClientMakesTheDocumentsRequests() async throws {
        let transport = FixtureTransport(APIFixtures([
            "createItem": [.response(status: 201, body: #"{"id":"item-9","title":"New","done":false}"#)],
            "getItem": [.response(status: 200, body: #"{"id":"a b","title":"Spaced","done":true}"#)],
            "deleteItem": [.response(status: 204, body: "")],
            "listItems": [.response(status: 200, body: "[]")],
        ]))
        let client = APIClient(transport: transport)
        let created = try await client.createItem(body: API.NewItem(title: "New"))
        XCTAssertEqual(created, API.Item(id: "item-9", title: "New", done: false))
        _ = try await client.getItem(itemId: "a b")
        try await client.deleteItem(itemId: "a b")
        _ = try await client.listItems(limit: 5)
        let sent = await transport.sent
        XCTAssertEqual(sent.map(\.method), ["POST", "GET", "DELETE", "GET"])
        XCTAssertEqual(sent.map(\.path), ["/items", "/items/a%20b", "/items/a%20b", "/items"])
        XCTAssertEqual(sent[0].body, Data(#"{"title":"New"}"#.utf8))
        XCTAssertEqual(sent[3].query, [URLQueryItem(name: "limit", value: "5")])
    }

    func testEachStatusIsTheErrorItMeans() async {
        let cases: [(FixtureAnswer, APIError)] = [
            (.response(status: 401, body: ""), .denied(status: 401)),
            (.response(status: 503, body: ""), .unavailable(status: 503)),
            (.cancelled, .cancelled),
            (.offline, .offline),
        ]
        for (answer, expected) in cases {
            let client = APIClient(transport: FixtureTransport(APIFixtures(["listItems": [answer]])))
            do {
                _ = try await client.listItems()
                XCTFail("\(answer) answered items")
            } catch {
                XCTAssertEqual(error as? APIError, expected)
            }
        }
    }

    func testABodyUnlikeTheDocumentIsUndecodable() async {
        let client = APIClient(transport: FixtureTransport(APIFixtures(["listItems": [.response(status: 200, body: "{}")]])))
        do {
            _ = try await client.listItems()
            XCTFail("an object answered as a list")
        } catch APIError.undecodable {
        } catch {
            XCTFail("\(error)")
        }
    }
}

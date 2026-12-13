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

    /// The live transport, over a session whose requests a stub protocol
    /// answers in place of the service: the URL, method, headers and body
    /// it sends, the status and body it answers, and the errors it names.
    func testTheLiveTransportSendsTheRequestAndNamesWhatCameBack() async throws {
        let transport = URLSessionTransport(baseURL: URL(string: "https://api.example.test/v1")!, token: "t0k", session: StubService.session)
        StubService.answer = .success((201, Data(#"{"id":"item-9"}"#.utf8)))
        let created = try await transport.send(APIRequest(operation: "createItem", method: "POST", path: "/items",
                                                          query: [URLQueryItem(name: "limit", value: "5")], body: Data(#"{"title":"New"}"#.utf8)))
        XCTAssertEqual(created, APIResponse(status: 201, body: Data(#"{"id":"item-9"}"#.utf8)))
        let sent = try XCTUnwrap(StubService.sent.last)
        XCTAssertEqual(sent.request.url?.absoluteString, "https://api.example.test/v1/items?limit=5")
        XCTAssertEqual(sent.request.httpMethod, "POST")
        XCTAssertEqual(sent.request.value(forHTTPHeaderField: "Authorization"), "Bearer t0k")
        XCTAssertEqual(sent.request.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertEqual(sent.request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(sent.body, Data(#"{"title":"New"}"#.utf8))

        let anonymous = URLSessionTransport(baseURL: URL(string: "https://api.example.test")!, token: nil, session: StubService.session)
        StubService.answer = .success((204, Data()))
        let listed = try await anonymous.send(APIRequest(operation: "listItems", method: "GET", path: "/items"))
        XCTAssertEqual(listed.status, 204)
        let bare = try XCTUnwrap(StubService.sent.last)
        XCTAssertEqual(bare.request.url?.absoluteString, "https://api.example.test/items")
        XCTAssertNil(bare.request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertNil(bare.request.value(forHTTPHeaderField: "Content-Type"))

        for (failure, expected) in [(URLError.Code.notConnectedToInternet, APIError.offline), (.cancelled, .cancelled)] {
            StubService.answer = .failure(URLError(failure))
            do {
                _ = try await anonymous.send(APIRequest(operation: "listItems", method: "GET", path: "/items"))
                XCTFail("\(failure) answered")
            } catch {
                XCTAssertEqual(error as? APIError, expected)
            }
        }
        StubService.answer = .failure(URLError(.timedOut))
        do {
            _ = try await anonymous.send(APIRequest(operation: "listItems", method: "GET", path: "/items"))
            XCTFail("a timeout answered")
        } catch {
            XCTAssertEqual((error as? URLError)?.code, .timedOut, "any other failure is the session's own: \(error)")
        }
    }
}

/// The service a live transport's session reaches in a test: each request
/// kept with its body, answered by `answer`, nothing sent anywhere.
final class StubService: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var answer: Result<(Int, Data), URLError> = .success((200, Data()))
    nonisolated(unsafe) static var sent: [(request: URLRequest, body: Data?)] = []

    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubService.self]
        return URLSession(configuration: configuration)
    }()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        // A session hands the protocol its body as a stream.
        var body = request.httpBody
        if body == nil, let stream = request.httpBodyStream {
            var read = Data()
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                if count <= 0 { break }
                read.append(buffer, count: count)
            }
            stream.close()
            body = read
        }
        StubService.sent.append((request, body))
        switch StubService.answer {
        case let .success((status, data)):
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        case let .failure(error):
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

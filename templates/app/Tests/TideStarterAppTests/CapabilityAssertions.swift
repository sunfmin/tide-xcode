import Foundation
import TideScene
import TideStarterApp
import XCTest

/// What every capability module's flow holds to (`tide-xcode help modules`):
/// each scenario meets its expectations, and one runs on each fixture,
/// `<module>-<fixture>`. `sentences` names each banner its states show and
/// the button that does what it tells the person to do, nil where it tells
/// them nothing to do: a state that says what to do offers it.
func assertCapability<P: Prototype>(
    _ flow: P.Type, module: String, sentences: [String: String?], file: StaticString = #filePath, line: UInt = #line
) {
    for scenario in P.scenarios {
        XCTAssertEqual(scenario.failures(), [], scenario.id, file: file, line: line)
        var run = scenario.start
        for step in [.advance(0)] + scenario.steps {
            run.take(step)
            let items = P.semantics(of: run.state)
            XCTAssertEqual(items.filter { $0.role == "title" }.count, 1, scenario.id, file: file, line: line)
            for banner in items where banner.role == "banner" {
                guard let button = sentences[banner.id] else {
                    XCTFail("\(scenario.id): “\(banner.label)” (\(banner.id)) is in no `sentences`", file: file, line: line)
                    continue
                }
                let offered = button == nil || items.contains { $0.id == button && ["button", "choice"].contains($0.role) }
                XCTAssertTrue(offered, "\(scenario.id): “\(banner.label)” offers no \(button ?? "")", file: file, line: line)
            }
        }
    }
    let ids = Set(P.scenarios.map(\.id))
    XCTAssertEqual(ids.count, P.scenarios.count, "scenario IDs repeat", file: file, line: line)
    for fixture in FixtureCase.allCases {
        XCTAssertTrue(ids.contains("\(module)-\(fixture.rawValue)"), "no scenario on the \(fixture.rawValue) fixture", file: file, line: line)
    }
}

/// The text of a file of the project, by its path from the project's root.
func projectFile(_ path: String) throws -> Data {
    let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return try Data(contentsOf: root.appendingPathComponent(path))
}

/// The service a live client's session reaches in a test: each request
/// answered by `answer`, the last kept with its body, nothing sent anywhere.
final class StubService: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var answer: Result<(Int, Data), URLError> = .success((200, Data()))
    nonisolated(unsafe) static var sent: (request: URLRequest, body: Data?)?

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
        StubService.sent = (request, body)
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

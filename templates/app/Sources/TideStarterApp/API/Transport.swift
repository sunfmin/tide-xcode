import Foundation

/// One HTTP request an operation of `api/openapi.json` makes.
public struct APIRequest: Equatable, Sendable {
    /// The operation's `operationId`: what a fixture answers by.
    public var operation: String
    public var method: String
    public var path: String
    public var query: [URLQueryItem]
    public var body: Data?

    public init(operation: String, method: String, path: String, query: [URLQueryItem] = [], body: Data? = nil) {
        self.operation = operation
        self.method = method
        self.path = path
        self.query = query
        self.body = body
    }

    /// The query items whose value is given.
    public static func query(_ items: (String, (any CustomStringConvertible)?)...) -> [URLQueryItem] {
        items.compactMap { name, value in value.map { URLQueryItem(name: name, value: $0.description) } }
    }

    /// A path parameter, escaped for one segment.
    public static func segment(_ value: any CustomStringConvertible) -> String {
        value.description.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? value.description
    }

    public static func json(_ body: some Encodable) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(body)
    }
}

/// What the service answered.
public struct APIResponse: Codable, Equatable, Sendable {
    public var status: Int
    public var body: Data

    public init(status: Int, body: Data = Data()) {
        self.status = status
        self.body = body
    }

    /// The body as `T` when the status is a success; each other status as
    /// the error it means.
    public func decode<T: Decodable>(_ type: T.Type) throws -> T {
        try check()
        do {
            return try JSONDecoder().decode(T.self, from: body)
        } catch {
            throw APIError.undecodable("\(error)")
        }
    }

    public func check() throws {
        switch status {
        case 200..<300: return
        case 401, 403: throw APIError.denied(status: status)
        case 500..<600, 408, 429: throw APIError.unavailable(status: status)
        default: throw APIError.failed("The service answered \(status).")
        }
    }
}

/// Why an operation failed.
public enum APIError: Error, Equatable {
    case cancelled
    /// 401 or 403: the user or the app may not do this.
    case denied(status: Int)
    /// 5xx, 408 or 429: worth a retry.
    case unavailable(status: Int)
    case offline
    case failed(String)
    /// The body is not what the document declares.
    case undecodable(String)
}

/// How a request reaches the service: the module's replaceable dependency.
public protocol HTTPTransport: Sendable {
    func send(_ request: APIRequest) async throws -> APIResponse
}

extension HTTPTransport {
    public func call<T: Decodable>(_ request: APIRequest, returning type: T.Type) async throws -> T {
        try await send(request).decode(type)
    }

    public func call(_ request: APIRequest) async throws {
        try await send(request).check()
    }
}

/// The live transport: URLSession, to the service at `API_BASE_URL`, with
/// `API_TOKEN` as its bearer token when set. Both come from the
/// environment, never the project's files.
public struct URLSessionTransport: HTTPTransport {
    let baseURL: URL
    let token: String?
    let session: URLSession

    public init(baseURL: URL, token: String? = Configuration.value("API_TOKEN"), session: URLSession = .shared) {
        self.baseURL = baseURL
        self.token = token
        self.session = session
    }

    /// The transport `API_BASE_URL` names; nil while it is not set.
    public static func configured() -> URLSessionTransport? {
        Configuration.value("API_BASE_URL").flatMap(URL.init(string:)).map { URLSessionTransport(baseURL: $0) }
    }

    public func send(_ request: APIRequest) async throws -> APIResponse {
        var components = URLComponents(url: baseURL.appendingPathComponent(request.path), resolvingAgainstBaseURL: false)!
        if !request.query.isEmpty { components.queryItems = request.query }
        var urlRequest = URLRequest(url: components.url!)
        urlRequest.httpMethod = request.method
        urlRequest.httpBody = request.body
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        if request.body != nil { urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        if let token { urlRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        do {
            let (data, response) = try await session.data(for: urlRequest)
            return APIResponse(status: (response as? HTTPURLResponse)?.statusCode ?? 0, body: data)
        } catch let error as URLError where error.code == .cancelled {
            throw APIError.cancelled
        } catch let error as URLError where error.code == .notConnectedToInternet {
            throw APIError.offline
        } catch is CancellationError {
            throw APIError.cancelled
        }
    }
}

/// One answer of a fixture: a response, or the request never answered.
public enum FixtureAnswer: Codable, Equatable, Sendable {
    case response(status: Int, body: String)
    case cancelled
    case offline

    func answer() throws -> APIResponse {
        switch self {
        case .response(let status, let body): return APIResponse(status: status, body: Data(body.utf8))
        case .cancelled: throw APIError.cancelled
        case .offline: throw APIError.offline
        }
    }
}

/// The service's fixtures: what each operation answers in turn (the last
/// one again once the others are used).
public struct APIFixtures: Codable, Equatable, Sendable {
    public var answers: [String: [FixtureAnswer]]
    public var latency: Int

    public init(_ answers: [String: [FixtureAnswer]], latency: Int = 300) {
        self.answers = answers
        self.latency = latency
    }

    static let items = #"[{"id":"item-1","title":"Plan the first screen","done":false},{"id":"item-2","title":"Review it","done":true,"tags":["review"]}]"#

    public static let success = APIFixtures(["listItems": [.response(status: 200, body: items)]])
    public static let cancellation = APIFixtures(["listItems": [.cancelled]])
    public static let denial = APIFixtures(["listItems": [.response(status: 403, body: "")]])
    public static let recovery = APIFixtures(["listItems": [.response(status: 503, body: ""), .response(status: 200, body: items)]])

    public static func of(_ fixture: FixtureCase) -> APIFixtures {
        switch fixture {
        case .success: return success
        case .cancellation: return cancellation
        case .denial: return denial
        case .recovery: return recovery
        }
    }

    mutating func next(_ operation: String) -> FixtureAnswer {
        guard var queue = answers[operation], !queue.isEmpty else {
            return .response(status: 501, body: "")
        }
        let answer = queue.count > 1 ? queue.removeFirst() : queue[0]
        answers[operation] = queue
        return answer
    }
}

/// The transport on its fixtures, recording each request it was sent.
public actor FixtureTransport: HTTPTransport {
    public private(set) var fixtures: APIFixtures
    public private(set) var sent: [APIRequest] = []

    public init(_ fixtures: APIFixtures) { self.fixtures = fixtures }

    public func send(_ request: APIRequest) async throws -> APIResponse {
        sent.append(request)
        return try fixtures.next(request.operation).answer()
    }
}

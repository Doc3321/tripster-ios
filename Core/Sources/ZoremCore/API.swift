import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct APIError: Error, Equatable, Sendable {
    public var status: Int
    public var code: String
    public init(status: Int, code: String) { self.status = status; self.code = code }
}

/// The site's own JSON API. Trip membership and the account session are cookies the server sets;
/// the system cookie store keeps them between launches.
public struct API: Sendable {
    public typealias Transport = @Sendable (URLRequest) async throws -> (Data, Int)
    public let base: URL
    private let transport: Transport

    public init(base: URL, transport: @escaping Transport) { self.base = base; self.transport = transport }

    public init(base: URL) {
        self.init(base: base) { request in
            let (data, response) = try await URLSession.shared.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        }
    }

    private struct Failure: Decodable { var error: String? }
    private struct Places: Decodable { var places: [Place] }
    private struct Created: Decodable { var code: String }
    private struct Ignored: Decodable {}

    func call<T: Decodable>(_ method: String, _ path: String, body: [String: any Sendable]? = nil, as: T.Type) async throws -> T {
        var request = URLRequest(url: base.appendingPathComponent(path))
        request.httpMethod = method
        request.timeoutInterval = 20
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, status) = try await transport(request)
        guard (200..<300).contains(status) else {
            throw APIError(status: status, code: (try? JSONDecoder().decode(Failure.self, from: data))?.error ?? "http_\(status)")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    public func places() async throws -> [Place] { try await call("GET", "api/catalog", as: Places.self).places }
    public func place(_ slug: String) async throws -> PlaceDetail { try await call("GET", "api/catalog/\(slug)", as: PlaceDetail.self) }

    public func trip(_ code: String) async throws -> Trip { try await call("GET", "api/trips/\(code)", as: Trip.self) }
    public func createTrip(title: String, name: String, cover: String) async throws -> String {
        try await call("POST", "api/trips", body: ["title": title, "name": name, "emoji": cover], as: Created.self).code
    }
    public func join(_ code: String, name: String) async throws { _ = try await call("POST", "api/trips/\(code)/join", body: ["name": name], as: Ignored.self) }
    public func vote(_ code: String, option: String) async throws { _ = try await call("POST", "api/trips/\(code)/vote", body: ["optionId": option], as: Ignored.self) }
    public func lock(_ code: String) async throws { _ = try await call("POST", "api/trips/\(code)/lock", as: Ignored.self) }
    public func suggest(_ code: String, kind: String, label: String, hotelSlug: String? = nil) async throws {
        var body: [String: any Sendable] = ["kind": kind, "label": label]
        if let hotelSlug { body["meta"] = ["hotelSlug": hotelSlug] }
        _ = try await call("POST", "api/trips/\(code)/options", body: body, as: Ignored.self)
    }
}

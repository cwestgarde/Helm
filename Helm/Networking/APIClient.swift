import Foundation

enum APIError: LocalizedError {
    case badURL
    case http(Int, String)
    case decoding(String)
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .badURL: return "Invalid URL."
        case let .http(code, body):
            let snippet = body.prefix(240)
            return "HTTP \(code)\(snippet.isEmpty ? "" : ": \(snippet)")"
        case let .decoding(msg): return "Could not parse response: \(msg)"
        case let .transport(msg): return msg
        }
    }
}

/// Minimal async HTTP client shared by all service integrations.
struct APIClient {
    var session: URLSession = .shared

    func get<T: Decodable>(_ type: T.Type,
                           url: URL,
                           headers: [String: String] = [:],
                           query: [URLQueryItem] = [],
                           decoder: JSONDecoder = .init()) async throws -> T {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        if !query.isEmpty {
            let existing = components?.queryItems ?? []
            components?.queryItems = existing + query
        }
        guard let finalURL = components?.url else { throw APIError.badURL }

        var request = URLRequest(url: finalURL)
        request.httpMethod = "GET"
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        return try await send(type, request: request, decoder: decoder)
    }

    func post<T: Decodable>(_ type: T.Type,
                            url: URL,
                            body: Data?,
                            headers: [String: String] = [:],
                            decoder: JSONDecoder = .init()) async throws -> T {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        return try await send(type, request: request, decoder: decoder)
    }

    func patch<T: Decodable>(_ type: T.Type,
                             url: URL,
                             body: Data?,
                             headers: [String: String] = [:],
                             decoder: JSONDecoder = .init()) async throws -> T {
        var request = URLRequest(url: url)
        request.httpMethod = "PATCH"
        request.httpBody = body
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        return try await send(type, request: request, decoder: decoder)
    }

    func put<T: Decodable>(_ type: T.Type,
                           url: URL,
                           body: Data?,
                           headers: [String: String] = [:],
                           decoder: JSONDecoder = .init()) async throws -> T {
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.httpBody = body
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        return try await send(type, request: request, decoder: decoder)
    }

    /// Fire-and-forget write — accepts empty or JSON responses.
    func write(method: String,
               url: URL,
               body: Data?,
               headers: [String: String] = [:]) async throws {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.transport(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else {
            throw APIError.transport("No HTTP response.")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw APIError.http(http.statusCode, String(data: data, encoding: .utf8) ?? "")
        }
    }

    /// Lightweight reachability check — returns status code and round-trip ms.
    func ping(url: URL, method: String = "GET", headers: [String: String] = [:], timeout: TimeInterval = 8) async -> (ok: Bool, ms: Int, code: Int) {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = timeout
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        let start = Date()
        do {
            let (_, response) = try await session.data(for: request)
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            guard let http = response as? HTTPURLResponse else { return (false, ms, 0) }
            let ok = (200..<400).contains(http.statusCode)
            return (ok, ms, http.statusCode)
        } catch {
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            return (false, ms, 0)
        }
    }

    /// PostgREST exact row count via `Prefer: count=exact`.
    func count(url: URL, headers: [String: String], query: [URLQueryItem] = []) async -> Int? {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.queryItems = query
        guard let finalURL = components?.url else { return nil }

        var request = URLRequest(url: finalURL)
        request.httpMethod = "GET"
        var h = headers
        h["Prefer"] = "count=exact"
        h["Range"] = "0-0"
        h.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }

        do {
            let (_, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  let range = http.value(forHTTPHeaderField: "Content-Range") else { return nil }
            // format: 0-0/42
            guard let total = range.split(separator: "/").last, let n = Int(total) else { return nil }
            return n
        } catch {
            return nil
        }
    }

    private func send<T: Decodable>(_ type: T.Type,
                                    request: URLRequest,
                                    decoder: JSONDecoder) async throws -> T {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.transport(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw APIError.transport("No HTTP response.")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw APIError.http(http.statusCode, String(data: data, encoding: .utf8) ?? "")
        }
        if T.self == EmptyResponse.self, let empty = EmptyResponse() as? T {
            return empty
        }
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError.decoding(error.localizedDescription)
        }
    }
}

struct EmptyResponse: Decodable {}

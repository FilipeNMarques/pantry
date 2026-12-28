import Foundation

/// Where the kitchen's data lives, as a strategy: ``KitchenAPI`` reads the restaurant's server, and the tests and previews
/// bring their own.
///
/// Given a version, ``week(after:)`` answers as soon as the week changes from it. Without a change it still answers after
/// a while, with the same version, and the caller asks again.
protocol KitchenService: Sendable {
    func week(after version: Int?) async throws -> Week

    func startOver() async throws
}

struct KitchenAPI: KitchenService {
    let site: URL

    // The server gives each visitor a kitchen of their own, and names the visitor in a cookie.
    var visitor: String? {
        HTTPCookieStorage.shared.cookies(for: site)?.first { Cookie(rawValue: $0.name) == .visitor }?.value
    }

    private enum Cookie: String {
        case visitor
    }

    private var address: URL { site.appending(path: "api/week") }

    func week(after version: Int?) async throws -> Week {
        let query = version.map { [URLQueryItem(name: "after", value: String($0))] } ?? []
        let data = try await answer(to: URLRequest(url: address.appending(queryItems: query)))
        return try JSONDecoder().decode(Week.self, from: data)
    }

    func startOver() async throws {
        var request = URLRequest(url: address)
        request.httpMethod = "DELETE"
        _ = try await answer(to: request)
    }

    private func answer(to request: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }
}

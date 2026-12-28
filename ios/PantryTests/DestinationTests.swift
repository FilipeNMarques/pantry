import Foundation
import Testing
@testable import Pantry

struct DestinationTests {
    @Test(arguments: [
        ("https://pantry.example/callback?code=c1", Destination.site),
        ("about:blank", .site),
        ("https://tensorpass.app/open?url=https%3A%2F%2Fpantry.example%2F", .tensorPass),
        ("x-safari-https://pantry.example/", .system),
        ("https://plan.tensorpass.app/billing", .system),
        ("someapp://open", .blocked),
    ])
    func `each address opens where it belongs`(address: String, destination: Destination) throws {
        let url = try #require(URL(string: address))
        #expect(Destination(url, site: URL(string: "https://pantry.example")!) == destination)
    }

    @Test func `the chat opens in TensorPass with its whole address`() throws {
        let page = try #require(URL(string: "https://pantry.example/?visitor=v1"))
        let link = URL.tensorPass(opening: page)
        let items = URLComponents(url: link, resolvingAgainstBaseURL: false)?.queryItems
        #expect(items == [URLQueryItem(name: "url", value: page.absoluteString)])
        #expect(Destination(link, site: page) == .tensorPass)
    }
}

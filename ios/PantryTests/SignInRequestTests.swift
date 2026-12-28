import Foundation
import Testing
@testable import Pantry

struct SignInRequestTests {
    private func request(page: String, callbackName: String, callback: String) -> SignInRequest? {
        var url = URLComponents(string: page)!
        url.queryItems = [URLQueryItem(name: callbackName, value: callback), URLQueryItem(name: "state", value: "s1")]
        return SignInRequest(url.url!, site: URL(string: "http://localhost:7107")!)
    }

    @Test(arguments: [
        ("https://openrouter.ai/auth", "callback_url"),
        ("https://plan.tensorpass.app/signin", "redirect_uri"),
    ])
    func `an answer goes to the site's return page`(page: String, callbackName: String) throws {
        let request = request(page: page, callbackName: callbackName, callback: "http://localhost:7107/callback")
        let answer = URL(string: "aiconnecthost://signed-in?code=a%2Bb&state=s1")
        #expect(try #require(request).returnPage(with: answer)?.absoluteString
            == "http://localhost:7107/callback?code=a%2Bb&state=s1")
    }

    @Test(arguments: [nil, URL(string: "aiconnecthost://signed-in?code=c1&state=another")])
    func `a closed sheet or another sign in's answer is a declined sign in`(answer: URL?) throws {
        let request = request(page: "https://openrouter.ai/auth", callbackName: "callback_url",
                              callback: "http://localhost:7107/callback")
        #expect(try #require(request).isDeclined(by: answer))
        #expect(try #require(request).returnPage(with: answer)?.absoluteString
            == "http://localhost:7107/callback?error=access_denied&state=s1")
    }

    @Test func `a sign in that returns to another site is refused`() {
        #expect(request(page: "https://openrouter.ai/auth", callbackName: "callback_url",
                        callback: "https://evil.example/callback") == nil)
    }
}

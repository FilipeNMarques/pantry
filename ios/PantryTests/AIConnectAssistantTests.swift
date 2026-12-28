import Foundation
import Testing
import WebKit
@testable import Pantry

/// Runs a page's script in the real web view, with the sign in page and the other apps replaced.
@MainActor
struct AIConnectAssistantTests {
    private static let origin = URL(string: "http://localhost:49151")!
    private static let signInPage = "https://openrouter.ai/auth?callback_url=http://localhost:49151/callback&state=s1"

    private let presenter = SpyPresenter()
    private let links = SpyLinks()

    private func run(_ script: String) -> AIConnectAssistant {
        let assistant = AIConnectAssistant(url: Self.origin, presenter: presenter, links: links) { nil }
        assistant.page.load(html: "<script>\(script)</script>", baseURL: Self.origin)
        return assistant
    }

    @Test(.timeLimit(.minutes(1)))
    func `a page that gets no popup signs in by itself, in the sheet`() async {
        let assistant = run("(window.open('') ?? window).location.href = '\(Self.signInPage)'")
        let opened = await presenter.pages.first { @Sendable _ in true }
        #expect(opened?.absoluteString == Self.signInPage)
        withExtendedLifetime(assistant) {}
    }

    @Test(.timeLimit(.minutes(1)))
    func `a hand over to the TensorPass app leaves the web view`() async {
        let assistant = run("location.href = 'https://tensorpass.app/open?url=x'")
        let opened = await links.opened.first { @Sendable _ in true }
        #expect(opened?.absoluteString == "https://tensorpass.app/open?url=x")
        withExtendedLifetime(assistant) {}
    }

    @Test(.timeLimit(.minutes(1)))
    func `an account after a sign in reads as a success`() async throws {
        presenter.answer = URL(string: "aiconnecthost://signed-in?code=c1&state=s1")
        let assistant = run("location.href = '\(Self.signInPage)'")
        // No site runs at this address, so the return page fails to load, and the page that asked stays.
        while assistant.notice == nil {
            try? await Task.sleep(for: .milliseconds(10))
        }
        try await assistant.page.callJavaScript("webkit.messageHandlers.account.postMessage('openrouter')")
        while assistant.notice != AIConnectOutcome.connected(.openRouter).notice {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test
    func `the chat's address names the visitor, so both keep one kitchen`() {
        let assistant = AIConnectAssistant(url: Self.origin, presenter: presenter, links: links) { "v1" }
        assistant.load()
        #expect(assistant.page.url?.query() == "visitor=v1")
    }

    @Test(.timeLimit(.minutes(1)))
    func `a chat that cannot load reads as an error`() async {
        let assistant = AIConnectAssistant(url: URL(string: "http://localhost:49151")!, presenter: presenter, links: links) { nil }
        assistant.load()
        while assistant.notice == nil {
            try? await Task.sleep(for: .milliseconds(10))
        }
        #expect(assistant.notice?.kind == .error)
        #expect(!assistant.hasLoaded)
    }

    @Test
    func `a server error reads as an error, and its page is not shown`() throws {
        let assistant = AIConnectAssistant(url: Self.origin, presenter: presenter, links: links) { nil }
        let response = HTTPURLResponse(url: Self.origin, statusCode: 500, httpVersion: nil, headerFields: nil)
        #expect(!assistant.accepts(try #require(response)))
        #expect(assistant.notice?.kind == .error)
        #expect(!assistant.hasLoaded)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a chat that crashed and cannot come back reads as an error`() async {
        let assistant = AIConnectAssistant(url: URL(string: "http://localhost:49151")!, presenter: presenter, links: links) { nil }
        assistant.recover(from: WebPage.NavigationError.webContentProcessTerminated)
        while assistant.notice == nil {
            try? await Task.sleep(for: .milliseconds(10))
        }
        #expect(assistant.notice?.kind == .error)
        #expect(!assistant.hasLoaded)
    }

    @Test(.timeLimit(.minutes(1)))
    func `the page names the account, and its end reads as a warning`() async throws {
        let assistant = run("webkit.messageHandlers.account.postMessage('openrouter')")
        while assistant.account == nil {
            try? await Task.sleep(for: .milliseconds(10))
        }
        #expect(assistant.account == "OpenRouter")
        #expect(assistant.notice == nil)
        try await assistant.page.callJavaScript("webkit.messageHandlers.account.postMessage(null)")
        while assistant.account != nil {
            try? await Task.sleep(for: .milliseconds(10))
        }
        #expect(assistant.notice == AIConnectOutcome.disconnected.notice)
    }
}

@MainActor
private final class SpyPresenter: SignInPresenter {
    let pages: AsyncStream<URL>
    var answer: URL?
    private let shown: AsyncStream<URL>.Continuation

    init() {
        (pages, shown) = AsyncStream.makeStream()
    }

    func answer(from page: URL) async -> URL? {
        shown.yield(page)
        return answer
    }
}

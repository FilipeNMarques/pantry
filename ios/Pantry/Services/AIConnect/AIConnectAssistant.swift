import Observation
import SwiftUI
import WebKit

/// The assistant through AI Connect: the site's chat, in SwiftUI's `WebView`, with the app around it as its browser.
///
/// The manager signs in to their own AI account, so each answer runs there and costs the app's maker nothing.
/// A `WebPage` opens no second window, so AI Connect takes the path it keeps for a blocked popup:
///
/// 1. The page sends itself to the provider. The address reads as a ``SignInRequest``, and the load is cancelled.
/// 2. ``SignInPresenter`` shows the provider's page outside the web view, since Google refuses to sign in inside one.
/// 3. The answer loads in the page, which trades it for a credential and returns to the chat. The app never holds one.
///
/// The page tells the app which account answers, by name alone. ``AIConnectOutcome`` lists every way this can turn out.
///
/// ``load()`` puts the app's visitor in the page's address, so the chat's tools and the native screens share one
/// kitchen. AI Connect opens that same address in Safari or in its own app, and an order approved there lands here too.
///
/// A ChatGPT, Claude, Gemini or Grok plan answers only through AI Wallet, which no web view inside an app can reach.
/// `AIConnectOutside.swift` opens the chat where the wallet is.
@MainActor
@Observable
final class AIConnectAssistant: NSObject {
    private(set) var hasLoaded = false
    var notice: Notice?
    private var connected: AIConnectAccount?

    let url: URL
    @ObservationIgnored private(set) lazy var page = makePage()
    @ObservationIgnored private var signIn: Task<Void, Never>?
    @ObservationIgnored private let visitor: () -> String?
    @ObservationIgnored private let presenter: any SignInPresenter
    @ObservationIgnored let links: any LinkOpener

    init(
        url: URL,
        presenter: any SignInPresenter = SignInSheet(),
        links: any LinkOpener = SystemLinkOpener(),
        visitor: @escaping () -> String?
    ) {
        self.url = url
        self.visitor = visitor
        self.presenter = presenter
        self.links = links
        super.init()
        Task { await follow() }
    }

    func load() {
        notice = nil
        page.load(URLRequest(url: address))
    }

    var address: URL {
        url.appending(queryItems: visitor().map { [URLQueryItem(name: "visitor", value: $0)] } ?? [])
    }

    private func makePage() -> WebPage {
        let configuration = WebPage.Configuration()
        configuration.userContentController.add(self, name: "account")
        let page = WebPage(configuration: configuration, navigationDecider: self)
        #if DEBUG
        page.isInspectable = true
        #endif
        return page
    }

    private func start(_ request: SignInRequest) {
        signIn?.cancel()
        signIn = Task {
            let answer = await presenter.answer(from: request.page)
            guard !Task.isCancelled, let returnPage = request.returnPage(with: answer) else { return }
            page.load(URLRequest(url: returnPage))
            if request.isDeclined(by: answer) {
                signIn = nil
                return
            }
            // The page still trades the code for a credential, and says nothing when that fails.
            try? await Task.sleep(for: .seconds(20))
            guard !Task.isCancelled else { return }
            signIn = nil
            load()
            report(.signInFailed)
        }
    }

    private func report(_ outcome: AIConnectOutcome) {
        notice = outcome.notice
    }

    private func lose(_ reason: String) {
        hasLoaded = false
        report(.unreachable(reason))
    }

    private func open(_ url: URL, in destination: Destination) {
        Task {
            switch destination {
            case .site: page.load(URLRequest(url: url))
            case .tensorPass: await links.openInApp(url)
            case .system: await links.open(url)
            case .blocked: break
            }
        }
    }
}

extension AIConnectAssistant: Assistant {
    var account: String? { connected?.name }

    var screen: some View {
        WebView(page)
            .webViewBackForwardNavigationGestures(.disabled)
    }
}

// MARK: - Account

extension AIConnectAssistant: WKScriptMessageHandler {
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        // The site's page alone speaks for the account, and not a frame inside it.
        guard message.frameInfo.isMainFrame else { return }
        let account = (message.body as? String).flatMap(AIConnectAccount.init(rawValue:))
        if let account, let signIn {
            signIn.cancel()
            self.signIn = nil
            report(.connected(account))
        } else if account == nil, connected != nil {
            report(.disconnected)
        }
        connected = account
    }
}

// MARK: - Navigation

extension AIConnectAssistant: WebPage.NavigationDeciding {
    func decidePolicy(
        for action: WebPage.NavigationAction,
        preferences: inout WebPage.NavigationPreferences
    ) async -> WKNavigationActionPolicy {
        guard let url = action.request.url else { return .allow }
        // A frame inside the page is the page's own. A link to a new window has no target.
        if let target = action.target, !target.isMainFrame { return .allow }
        if let request = SignInRequest(url, site: self.url) {
            start(request)
            return .cancel
        }
        let destination = Destination(url, site: self.url)
        if destination == .site, action.target != nil {
            return .allow
        }
        open(url, in: destination)
        return .cancel
    }

    func decidePolicy(for response: WebPage.NavigationResponse) async -> WKNavigationResponsePolicy {
        accepts(response.response) ? .allow : .cancel
    }

    func accepts(_ response: URLResponse) -> Bool {
        guard let status = (response as? HTTPURLResponse)?.statusCode, status >= 400,
              response.url?.hasSameOrigin(as: url) == true
        else { return true }
        lose("The site answered: \(HTTPURLResponse.localizedString(forStatusCode: status)).")
        return false
    }

    // A page reports its loads in a sequence, which ends at each error. The next one starts at once, so none is missed.
    private func follow() async {
        while !Task.isCancelled {
            do {
                for try await event in page.navigations where event == .finished {
                    hasLoaded = true
                }
                return
            } catch {
                recover(from: error)
            }
        }
    }

    func recover(from error: any Error) {
        switch error {
        case WebPage.NavigationError.webContentProcessTerminated:
            load()
        case WebPage.NavigationError.failedProvisionalNavigation(let error as URLError) where error.code != .cancelled:
            lose(error.localizedDescription)
        default:
            // A navigation cancelled above ends here too, and the page is still there.
            break
        }
    }
}

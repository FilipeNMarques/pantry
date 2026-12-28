import Foundation

/// A sign in the page is about to open, read from the address it asks for.
///
/// An address counts only when it is a known account's page and returns to this site. The page keeps the PKCE verifier
/// and trades the code for a credential, so the app only carries the answer back. No answer, or the answer of another sign
/// in, goes back as a declined one, so the page stops waiting.
struct SignInRequest: Equatable {
    let page: URL
    private let callback: URLComponents
    private let state: String

    init?(_ url: URL, site: URL) {
        guard let account = AIConnectAccount.allCases.first(where: { url.isSamePage(as: $0.signInPage) }),
              let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let state = query.value(of: .state),
              let callback = query.value(of: account.callbackItem).flatMap(URL.init(string:)),
              callback.hasSameOrigin(as: site),
              let components = URLComponents(url: callback, resolvingAgainstBaseURL: false)
        else { return nil }
        self.page = url
        self.callback = components
        self.state = state
    }

    func isDeclined(by answer: URL?) -> Bool {
        guard let answer else { return true }
        let items = URLComponents(url: answer, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let answered = items.value(of: .state)
        return items.value(of: .error) != nil || (answered != nil && answered != state)
    }

    func returnPage(with answer: URL?) -> URL? {
        let items = answer.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?.percentEncodedQueryItems }
        let answered = items?.value(of: .state)
        // OpenRouter can leave the state out. AI Connect takes such an answer while its own OpenRouter sign in waits.
        let accepted = answered == nil || answered == state ? items : nil
        var components = callback
        components.percentEncodedQueryItems = (callback.percentEncodedQueryItems ?? []) + (accepted ?? [
            URLQueryItem(name: QueryItem.error.rawValue, value: "access_denied"),
            URLQueryItem(name: QueryItem.state.rawValue, value: state),
        ])
        return components.url
    }
}

enum QueryItem: String {
    case state, error
    case callbackURL = "callback_url"
    case redirectURI = "redirect_uri"
}

extension [URLQueryItem] {
    fileprivate func value(of item: QueryItem) -> String? {
        first { QueryItem(rawValue: $0.name) == item }?.value
    }
}

extension URL {
    func hasSameOrigin(as other: URL) -> Bool {
        scheme == other.scheme && host() == other.host() && port == other.port
    }

    fileprivate func isSamePage(as other: URL) -> Bool {
        hasSameOrigin(as: other) && path() == other.path()
    }
}

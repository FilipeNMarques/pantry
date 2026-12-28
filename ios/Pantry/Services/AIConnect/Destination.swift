import Foundation

/// Where an address the page asks for opens.
///
/// The site stays in the web view. A hand over to TensorPass goes to its app, whose own browser holds AI Wallet. Web, mail
/// and phone links go to the system, and a scheme this app does not know goes nowhere.
enum Destination: Equatable {
    case site
    case tensorPass
    case system
    case blocked

    init(_ url: URL, site: URL) {
        if url.hasSameOrigin(as: site) || url.knownScheme == .about {
            self = .site
        } else if url.hasSameOrigin(as: .tensorPass), url.path() == URL.tensorPass.path() {
            self = .tensorPass
        } else if url.knownScheme != nil {
            self = .system
        } else {
            self = .blocked
        }
    }
}

enum Scheme: String {
    case about, https, http, mailto, tel
    case safariHTTPS = "x-safari-https"
    case safariHTTP = "x-safari-http"
}

extension URL {
    fileprivate static let tensorPass = URL(string: "https://tensorpass.app/open")!

    // The TensorPass app's browser opens the page. Without the app, tensorpass.app offers to install it.
    static func tensorPass(opening page: URL) -> URL {
        tensorPass.appending(queryItems: [URLQueryItem(name: "url", value: page.absoluteString)])
    }

    var knownScheme: Scheme? { scheme.flatMap(Scheme.init) }
}

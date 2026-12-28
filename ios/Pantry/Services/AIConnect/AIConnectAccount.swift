import Foundation

/// The AI accounts AI Connect signs people in to: the name its page keeps, the address of the sign in page, and the query
/// item that names the site's return page.
///
/// To support another account, add a case. The compiler then asks for everything else it needs.
enum AIConnectAccount: String, CaseIterable {
    case openRouter = "openrouter"
    case tensorPass = "tensorpass"

    var name: String {
        switch self {
        case .openRouter: "OpenRouter"
        case .tensorPass: "TensorPass"
        }
    }

    var signInPage: URL {
        switch self {
        case .openRouter: URL(string: "https://openrouter.ai/auth")!
        case .tensorPass: URL(string: "https://plan.tensorpass.app/signin")!
        }
    }

    var callbackItem: QueryItem {
        switch self {
        case .openRouter: .callbackURL
        case .tensorPass: .redirectURI
        }
    }
}

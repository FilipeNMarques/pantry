import Foundation

/// Every way the AI Connect integration can turn out, and what the manager reads. This file is the one place to change
/// how a success, a warning or an error is handled.
///
/// | Outcome | Kind | When | What happens next |
/// | --- | --- | --- | --- |
/// | ``connected(_:)`` | Success | The page holds an account after a sign in | The banner leaves after 4 seconds |
/// | ``disconnected`` | Warning | The manager signed out in the chat, or the account ended | The banner leaves after 6 seconds, and the chat offers the sign in |
/// | ``signInFailed`` | Error | The provider answered, and no account came of it in 20 seconds | The banner stays until dismissed, and the chat offers the sign in again |
/// | ``unreachable(_:)`` | Error | The chat's page did not load, or it was lost and did not come back | The message stays until Try Again loads the page |
///
/// What goes wrong in the chat stays in the chat, which AI Connect words itself: a sign in the manager closed, a usage
/// limit, a tool that failed, an answer that broke off, an order the manager declined.
enum AIConnectOutcome: Equatable {
    case connected(AIConnectAccount)
    case disconnected
    case signInFailed
    case unreachable(String)

    var notice: Notice {
        switch self {
        case .connected(let account):
            Notice(kind: .success, title: "Connected to \(account.name)", message: "Answers now run on your account.")
        case .disconnected:
            Notice(kind: .warning, title: "AI account disconnected", message: "Your stock still works. Connect again to ask questions.")
        case .signInFailed:
            Notice(kind: .error, title: "The sign in did not go through", message: "Try again from the chat, or use another account.")
        case .unreachable(let reason):
            Notice(kind: .error, title: "The assistant did not load", message: reason)
        }
    }
}

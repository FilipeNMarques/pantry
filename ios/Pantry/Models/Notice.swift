import Foundation

/// Something the app tells the manager in a banner: what happened, and what to do next.
///
/// A success leaves by itself. A warning means the app goes on with less, and an error means something did not work.
struct Notice: Equatable, Sendable {
    enum Kind {
        case success, warning, error
    }

    let kind: Kind
    let title: String
    let message: String
}

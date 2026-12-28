import Foundation

/// Shows a provider's sign in page outside the web view, and returns the address the sign in came back to. It returns `nil`
/// when the manager closed the page, or when another sign in took its place.
@MainActor
protocol SignInPresenter: AnyObject {
    func answer(from page: URL) async -> URL?
}

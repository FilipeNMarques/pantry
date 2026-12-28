import AuthenticationServices

/// Shows the sign in page in the system's sheet, with `ASWebAuthenticationSession`. A Mac opens its default browser.
///
/// The sheet shares Safari's cookies, so someone signed in there is signed in here. It is also a browser Google accepts:
/// Google's sign in refuses web views, with the error `disallowed_useragent`.
///
/// A cancelled session can still answer after the next one opened, so each visit has an id and resumes once.
@MainActor
final class SignInSheet: NSObject, SignInPresenter {
    private struct Visit {
        let id: UUID
        let session: ASWebAuthenticationSession
        let continuation: CheckedContinuation<URL?, Never>
    }

    private static let callbackScheme = "aiconnecthost"

    private var visit: Visit?

    func answer(from page: URL) async -> URL? {
        cancel()
        return await withCheckedContinuation { continuation in
            let id = UUID()
            let session = ASWebAuthenticationSession(
                url: page,
                callback: .customScheme(Self.callbackScheme)
            ) { @Sendable [weak self] answer, _ in
                Task { @MainActor in self?.finish(id, with: answer) }
            }
            session.presentationContextProvider = self
            visit = Visit(id: id, session: session, continuation: continuation)
            if !session.start() {
                finish(id, with: nil)
            }
        }
    }

    private func cancel() {
        guard let visit else { return }
        visit.session.cancel()
        finish(visit.id, with: nil)
    }

    private func finish(_ id: UUID, with answer: URL?) {
        guard let visit, visit.id == id else { return }
        self.visit = nil
        visit.continuation.resume(returning: answer)
    }
}

extension SignInSheet: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        #if os(macOS)
        NSApplication.shared.keyWindow ?? ASPresentationAnchor()
        #else
        // A sign in starts with a tap in the chat, so there is a scene.
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first!
        return scene.keyWindow ?? UIWindow(windowScene: scene)
        #endif
    }
}

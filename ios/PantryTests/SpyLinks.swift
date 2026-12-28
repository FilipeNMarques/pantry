import Foundation
@testable import Pantry

@MainActor
final class SpyLinks: LinkOpener {
    let opened: AsyncStream<URL>
    private(set) var last: URL?
    var opens = true
    private let continuation: AsyncStream<URL>.Continuation

    init() {
        (opened, continuation) = AsyncStream.makeStream()
    }

    func open(_ url: URL) async -> Bool { note(url) }

    func openInApp(_ url: URL) async -> Bool { note(url) }

    #if os(macOS)
    func open(_ url: URL, inOneOf browsers: [String]) async -> Bool { note(url) }
    #endif

    private func note(_ url: URL) -> Bool {
        last = url
        continuation.yield(url)
        return opens
    }
}

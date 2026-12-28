import SwiftUI

/// Opens the addresses that do not belong in the web view: in Safari, or in the app that claims one as a universal link.
/// Each answers whether something opened.
@MainActor
protocol LinkOpener {
    @discardableResult
    func open(_ url: URL) async -> Bool

    @discardableResult
    func openInApp(_ url: URL) async -> Bool

    #if os(macOS)
    func open(_ url: URL, inOneOf browsers: [String]) async -> Bool
    #endif
}

struct SystemLinkOpener: LinkOpener {
    func open(_ url: URL) async -> Bool {
        // Safari answers `x-safari-https` but not `x-safari-http`, which a page on localhost asks for.
        let isPlain = url.knownScheme == .safariHTTP
        let page = isPlain ? URL(string: String(url.absoluteString.dropFirst("x-safari-".count))) : url
        #if os(macOS)
        return NSWorkspace.shared.open(page ?? url)
        #else
        return await UIApplication.shared.open(page ?? url)
        #endif
    }

    func openInApp(_ url: URL) async -> Bool {
        #if os(macOS)
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.requiresUniversalLinks = true
        let isOpen = (try? await NSWorkspace.shared.open(url, configuration: configuration)) != nil
        #else
        let isOpen = await UIApplication.shared.open(url, options: [.universalLinksOnly: true])
        #endif
        if isOpen { return true }
        return await open(url)
    }

    #if os(macOS)
    // The default browser if it is on the list, or else the first one installed.
    func open(_ url: URL, inOneOf browsers: [String]) async -> Bool {
        let workspace = NSWorkspace.shared
        let installed = browsers.compactMap { workspace.urlForApplication(withBundleIdentifier: $0) }
        let usual = workspace.urlForApplication(toOpen: url)
        guard let browser = installed.first(where: { $0 == usual }) ?? installed.first,
              (try? await workspace.open([url], withApplicationAt: browser, configuration: .init())) != nil
        else { return await open(url) }
        return true
    }
    #endif
}

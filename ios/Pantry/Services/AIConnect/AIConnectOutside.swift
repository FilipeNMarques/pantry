import Foundation

/// The ways to the manager's own ChatGPT, Claude, Gemini or Grok, which answer only through AI Wallet.
///
/// | Way | Where | The question |
/// | --- | --- | --- |
/// | Browser, on a Mac | The default browser if it takes the wallet's extension, or else the first one installed that does | The page suggests it |
/// | Safari, on an iPhone | The wallet's Safari extension, which comes with the TensorPass app | AI Connect puts it in the box |
/// | TensorPass, on an iPhone | The browser inside the TensorPass app | Left out |
///
/// The question goes in the fragment of the address, as AI Connect hands a page over to Safari. A browser keeps a fragment to
/// itself. The TensorPass link goes without it, since a phone without that app sends the link to a server.
///
/// Pantry cannot tell whether the wallet is there. AI Connect can, and says in the page what is missing.
extension AIConnectAssistant {
    #if os(macOS)
    // The browsers with a store for the wallet's extension. Safari on a Mac has none.
    private static let walletBrowsers = [
        "com.google.Chrome", "com.microsoft.edgemac", "com.brave.Browser", "com.operasoftware.Opera", "org.mozilla.firefox",
    ]

    var waysOutside: [WayOutside] {
        [WayOutside(
            kind: .browser,
            place: String(localized: "your browser"),
            label: String(localized: "Ask My Own AI in the Browser"),
            explanation: String(localized: "This chat opens in your browser with the question ready. AI Wallet, an extension for Chrome, Edge, Brave, Opera and Firefox, connects your ChatGPT, Claude, Gemini or Grok there."),
            otherwise: String(localized: "Open a browser, then try again.")
        )]
    }

    func open(_ way: WayOutside, asking question: String) async -> Bool {
        await links.open(address.asking(question), inOneOf: Self.walletBrowsers)
    }
    #else
    var waysOutside: [WayOutside] {
        [
            WayOutside(
                kind: .browser,
                place: "Safari",
                label: String(localized: "Ask My Own AI in Safari"),
                explanation: String(localized: "This chat opens in Safari with the question ready. AI Wallet, the Safari extension of the TensorPass app, connects your ChatGPT, Claude, Gemini or Grok there."),
                otherwise: String(localized: "Try TensorPass from the same menu.")
            ),
            WayOutside(
                kind: .app,
                place: "TensorPass",
                label: String(localized: "Ask My Own AI in TensorPass"),
                explanation: String(localized: "This chat opens in the TensorPass app, where your ChatGPT, Claude, Gemini or Grok is connected. Without the app, its website opens and offers it."),
                otherwise: String(localized: "Try Safari from the same menu.")
            ),
        ]
    }

    func open(_ way: WayOutside, asking question: String) async -> Bool {
        switch way.kind {
        case .browser: await links.open(address.asking(question).inSafari)
        case .app: await links.openInApp(.tensorPass(opening: address))
        }
    }
    #endif
}

extension URL {
    func asking(_ question: String) -> URL {
        var parts = URLComponents(url: self, resolvingAgainstBaseURL: false)
        let text = question.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(.init(charactersIn: "-_.~")))
        parts?.percentEncodedFragment = text.map { "aiconnect-draft=\($0)" }
        return parts?.url ?? self
    }

    // Safari opens this address whatever the default browser is. The other browsers of an iPhone take no extension.
    var inSafari: URL {
        URL(string: "x-safari-\(absoluteString)") ?? self
    }
}

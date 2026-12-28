import SwiftUI

@main
struct PantryApp: App {
    @State private var kitchen: Kitchen
    @State private var assistant: any Assistant
    @State private var handOver: HandOver
    @State private var showsAssistant = Self.opensAssistant

    init() {
        let service = KitchenAPI(site: .site)
        let kitchen = Kitchen(service: service)
        _kitchen = State(initialValue: kitchen)
        let assistant = AIConnectAssistant(url: .site) { service.visitor }
        _assistant = State(initialValue: assistant)
        _handOver = State(initialValue: HandOver(kitchen: kitchen, assistant: assistant))
        // For the app's whole life: on a Mac the menu bar item still counts with the window closed.
        Task { await kitchen.follow() }
    }

    #if os(macOS)
    private static let opensAssistant = true

    var body: some Scene {
        Window("Pantry", id: "kitchen") {
            ContentView(assistant: assistant, showsAssistant: $showsAssistant)
                .frame(minWidth: 760, minHeight: 560)
                .environment(kitchen)
                .environment(handOver)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1240, height: 820)
        .commands {
            KitchenCommands(kitchen: kitchen, assistant: assistant, handOver: handOver, showsAssistant: $showsAssistant)
        }

        MenuBarExtra {
            MenuBarView(showsAssistant: $showsAssistant)
                .environment(kitchen)
        } label: {
            Image(systemName: kitchen.shortages > 0 ? "exclamationmark.triangle.fill" : "leaf.fill")
            Text(kitchen.shortages > 0 ? "\(kitchen.shortages)" : "")
        }
        .menuBarExtraStyle(.window)
    }
    #else
    private static let opensAssistant = false

    var body: some Scene {
        WindowGroup {
            ContentView(assistant: assistant, showsAssistant: $showsAssistant)
                .environment(kitchen)
                .environment(handOver)
        }
    }
    #endif
}

extension URL {
    // The address in the `SITE_URL` build setting.
    fileprivate static var site: URL {
        guard let text = Bundle.main.object(forInfoDictionaryKey: "SiteURL") as? String, let url = URL(string: text) else {
            preconditionFailure("SITE_URL must hold the site's address")
        }
        return url
    }
}

import Foundation
import Observation

/// The round trip to the manager's own AI, which answers outside the app: out with the question, back with the order.
///
/// 1. ``take(_:)`` explains the way the first time, and only then. `explained` holds the way while the sheet asks.
/// 2. ``proceed()`` opens it with the kitchen's own question. Words the manager typed never leave by this path.
/// 3. ``comeBack()`` says so once, and only if an order landed since. With no order there is nothing to say.
///
/// The way back is a link that carries nothing. Anyone can open it, so the app comes to the front and does no more: what
/// was ordered comes from the restaurant's server, as always.
@MainActor
@Observable
final class HandOver {
    private(set) var explained: WayOutside?

    @ObservationIgnored private let kitchen: Kitchen
    @ObservationIgnored private let assistant: any Assistant
    @ObservationIgnored private let settings: UserDefaults
    @ObservationIgnored private var ordersBefore: Int?

    private static let hasExplained = "hasExplainedTheWayOutside"

    init(kitchen: Kitchen, assistant: any Assistant, settings: UserDefaults = .standard) {
        self.kitchen = kitchen
        self.assistant = assistant
        self.settings = settings
    }

    func take(_ way: WayOutside) {
        if settings.bool(forKey: Self.hasExplained) {
            open(way)
        } else {
            explained = way
        }
    }

    func proceed() {
        guard let way = explained else { return }
        settings.set(true, forKey: Self.hasExplained)
        explained = nil
        open(way)
    }

    func refuse() {
        explained = nil
    }

    func comeBack() {
        guard let before = ordersBefore, kitchen.ordersLanded > before else { return }
        ordersBefore = nil
        kitchen.notice = Notice(kind: .success, title: "Order placed with your own AI", message: "The stock already counts it.")
    }

    private func open(_ way: WayOutside) {
        ordersBefore = kitchen.ordersLanded
        Task {
            if await !assistant.open(way, asking: kitchen.question) {
                ordersBefore = nil
                kitchen.notice = Notice(kind: .error, title: "\(way.place) did not open", message: way.otherwise)
            }
        }
    }
}

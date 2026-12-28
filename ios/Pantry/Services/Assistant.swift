import Observation
import SwiftUI

/// The AI the manager talks to, as a strategy the app can swap.
///
/// The screens know this protocol alone. A service takes its place by conforming here, in a folder of its own with
/// everything about it, and by being chosen in ``PantryApp``. No screen changes.
///
/// `account` names the AI account that answers, once the manager connected one. `notice` is the last thing the service
/// has to say about itself. Each service words its own successes, warnings and errors.
///
/// Some accounts answer only outside the app. `waysOutside` lists the ways there, the best one first, and
/// ``open(_:asking:)`` takes one with a question of the app's own. It answers false when nothing opened.
@MainActor
protocol Assistant: AnyObject, Observable {
    associatedtype Screen: View

    var account: String? { get }
    var hasLoaded: Bool { get }
    var notice: Notice? { get set }
    var screen: Screen { get }
    var waysOutside: [WayOutside] { get }

    func load()
    func open(_ way: WayOutside, asking question: String) async -> Bool
}

/// A place outside the app where the assistant answers: a browser, or an app of the assistant's own. The service words it.
struct WayOutside: Identifiable, Equatable {
    enum Kind {
        case browser, app
    }

    let kind: Kind
    let place: String
    let label: String
    let explanation: String
    // What the manager can do when it does not open.
    let otherwise: String

    var id: Kind { kind }
}

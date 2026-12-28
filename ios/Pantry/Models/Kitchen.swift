import Foundation
import Observation

/// The restaurant's kitchen, as every window of the app shows it.
///
/// The chat never talks to the app. It changes the order on the server, through the site's MCP tools, once the manager
/// approves the call. ``follow()`` waits on the server for each change, so an approved order moves the native screens at
/// once. `ordersLanded` counts the times the order grew, whether by a new supplier or by more from one already on it.
///
/// A phone in the background stops the wait, and may miss a change. ``catchUp()`` reads the week at once on the way back.
///
/// A request that fails leaves the last week on screen and tries again. The second failure in a row becomes a `notice`,
/// since a network that has just come back may fail once. With no week to show yet, `failure` says why.
@MainActor
@Observable
final class Kitchen {
    private(set) var week: Week?
    private(set) var failure: String?
    var notice: Notice?
    private(set) var ordersLanded = 0
    var day = Weekday.friday

    @ObservationIgnored private let service: any KitchenService
    @ObservationIgnored private var request: Task<Week, any Error>?
    @ObservationIgnored private var isCatchingUp = false

    init(service: any KitchenService) {
        self.service = service
    }

    var shortages: Int { week?.shortages(on: day) ?? 0 }

    // The day on screen if it is short, or else the first one that is, so a question is worth an order.
    var shortDay: Weekday? {
        ([day] + Weekday.allCases).first { (week?.shortages(on: $0) ?? 0) > 0 }
    }

    // What the trip outside asks. The site's page takes these two questions and no other (index.html).
    var question: String {
        shortDay.map { "What runs out on \($0.name)? Prepare the order." } ?? "Are we ready for \(day.name)?"
    }

    func follow() async {
        var failures = 0
        while !Task.isCancelled {
            do {
                // Without a version the answer comes at once. After a failure the notice leaves with it.
                let version = failures > 0 || isCatchingUp ? nil : week?.version
                let next = try await ask(after: version, pause: failures > 0 ? .seconds(2) : nil)
                if let week, next.hasMoreOnOrder(than: week) {
                    ordersLanded += 1
                }
                week = next
                failure = nil
                // What went well has its own time on screen.
                if notice?.kind != .success {
                    notice = nil
                }
                failures = 0
            } catch {
                if isCatchingUp {
                    failures = 0
                    continue
                }
                failures += 1
                if week == nil {
                    failure = error.localizedDescription
                } else if failures > 1, notice == nil {
                    notice = Notice(kind: .warning, title: "Out of reach", message: "This is the last stock we saw. Trying again.")
                }
            }
        }
    }

    /// Drops the wait, or the pause after a failure, and reads the week now. The first answer needs no hurry: it is on its way.
    func catchUp() {
        guard week != nil || failure != nil else { return }
        isCatchingUp = true
        request?.cancel()
    }

    private func ask(after version: Int?, pause: Duration?) async throws -> Week {
        isCatchingUp = false
        let request = Task { [service] in
            if let pause { try await Task.sleep(for: pause) }
            return try await service.week(after: version)
        }
        self.request = request
        return try await withTaskCancellationHandler { try await request.value } onCancel: { request.cancel() }
    }

    func startOver() async {
        do {
            try await service.startOver()
        } catch {
            notice = Notice(kind: .error, title: "The week did not start over", message: "Check the connection, then try again.")
        }
    }
}

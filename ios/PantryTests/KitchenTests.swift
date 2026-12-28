import Foundation
import Testing
@testable import Pantry

@MainActor
struct KitchenTests {
    @Test
    func `the kitchen opens on Friday with what runs out first`() async throws {
        let week = try await SampleKitchen().week(after: nil)
        #expect(week.shortages(on: .friday) == 1)
        #expect(week.ingredients(on: .friday).map(\.name) == ["Salmon", "Lemons"])
        #expect(week.ingredients(on: .wednesday).map(\.name) == ["Lemons", "Salmon"])
    }

    @Test
    func `a bar draws what is missing of the need, or what is left of the stock`() {
        #expect(Week.Level(day: .friday, needed: 20, left: -5).share == 0.25)
        #expect(Week.Level(day: .friday, needed: 60, left: 100).share == 0.625)
        #expect(Week.Level(day: .friday, needed: 0, left: 0).share == 0)
    }

    @Test(.timeLimit(.minutes(1)))
    func `an order covers the day on screen, and more from the same supplier counts as another`() async {
        let (changes, change) = AsyncStream<Void>.makeStream()
        let kitchen = Kitchen(service: OrderingKitchen(changes: changes))
        let following = Task { await kitchen.follow() }
        await expect { kitchen.shortages == 1 }
        change.yield()
        await expect { kitchen.shortages == 0 && kitchen.week?.tickets.count == 1 }
        #expect(kitchen.ordersLanded == 1)
        change.yield()
        await expect { kitchen.ordersLanded == 2 && kitchen.week?.tickets.count == 1 }
        following.cancel()
    }

    @Test(.timeLimit(.minutes(1)))
    func `the notice leaves as soon as the kitchen is back, with nothing new to show`() async {
        let kitchen = Kitchen(service: RecoveringKitchen())
        let following = Task { await kitchen.follow() }
        await expect { kitchen.week != nil }
        await kitchen.startOver()
        #expect(kitchen.notice != nil)
        await expect { kitchen.notice == nil }
        following.cancel()
    }

    @Test(.timeLimit(.minutes(1)))
    func `an order that landed while the app was away shows at once, and leaves the good news up`() async {
        let service = SleepingKitchen()
        let kitchen = Kitchen(service: service)
        let following = Task { await kitchen.follow() }
        await expect { kitchen.week != nil }
        await service.order()
        kitchen.notice = Notice(kind: .success, title: "Sent", message: "")
        kitchen.catchUp()
        await expect { kitchen.ordersLanded == 1 }
        #expect(kitchen.shortages == 0)
        #expect(kitchen.notice?.kind == .success)
        following.cancel()
    }

    @Test(.timeLimit(.minutes(1)))
    func `a first read that fails on the way back says nothing`() async {
        let service = SleepingKitchen()
        let kitchen = Kitchen(service: service)
        let following = Task { await kitchen.follow() }
        await expect { kitchen.week != nil }
        await service.order()
        await service.failNext()
        kitchen.catchUp()
        await expect { kitchen.ordersLanded == 1 || kitchen.notice != nil }
        #expect(kitchen.notice == nil)
        following.cancel()
    }

    @Test(.timeLimit(.minutes(1)))
    func `a kitchen out of reach says why`() async {
        let kitchen = Kitchen(service: ClosedKitchen())
        let following = Task { await kitchen.follow() }
        await expect { kitchen.failure != nil }
        #expect(kitchen.week == nil)
        following.cancel()
    }

    @Test(.timeLimit(.minutes(1)))
    func `on a covered day the question for the manager's own AI is about the first short one`() async {
        let (changes, change) = AsyncStream<Void>.makeStream()
        let kitchen = Kitchen(service: OrderingKitchen(changes: changes))
        let following = Task { await kitchen.follow() }
        await expect { kitchen.week != nil }
        kitchen.day = .wednesday
        #expect(kitchen.shortages == 0)
        #expect(kitchen.shortDay == .friday)
        #expect(kitchen.question == "What runs out on Friday? Prepare the order.")
        kitchen.day = .saturday
        #expect(kitchen.question == "What runs out on Saturday? Prepare the order.")
        // Saturday takes three packs of salmon.
        for _ in 1...3 { change.yield() }
        await expect { Weekday.allCases.allSatisfy { kitchen.week?.shortages(on: $0) == 0 } }
        #expect(kitchen.shortDay == nil)
        #expect(kitchen.question == "Are we ready for Saturday?")
        following.cancel()
    }

    @Test(arguments: [([], 0), ([95], 95), ([95, 162, 18], 275), ([95, 18], 113)] as [([Double], Double)])
    func `the total adds up every order sent, and no longer counts one that was cancelled`(orders: [Double], total: Double) {
        let tickets = orders.enumerated().map { index, total in
            Week.Ticket(supplier: "Supplier \(index)", arrives: .thursday, lines: [], total: total)
        }
        #expect(Week(version: 1, days: [], ingredients: [], tickets: tickets).sentTotal == total)
    }

    @Test
    func `amounts follow the app's language, whatever the region of the device`() {
        #expect(95.0.dollars == "$95")
        #expect(29.4.amount(in: "kg") == "29.4 kg")
        #expect(1_500.0.amount(in: "g") == "1,500 g")
    }

    @Test
    func `the visitor is the one the server named in its cookie`() throws {
        let site = try #require(URL(string: "https://pantry.test"))
        let cookie = try #require(HTTPCookie(properties: [.name: "visitor", .value: "v1", .domain: "pantry.test", .path: "/"]))
        HTTPCookieStorage.shared.setCookie(cookie)
        defer { HTTPCookieStorage.shared.deleteCookie(cookie) }
        #expect(KitchenAPI(site: site).visitor == "v1")
    }

    @Test
    func `a week that did not start over says so`() async {
        let kitchen = Kitchen(service: ClosedKitchen())
        await kitchen.startOver()
        #expect(kitchen.notice?.kind == .error)
    }

    private func expect(_ condition: () -> Bool) async {
        while !condition(), !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(10))
        }
        #expect(condition())
    }
}

struct OrderingKitchen: KitchenService {
    let changes: AsyncStream<Void>

    func week(after version: Int?) async throws -> Week {
        guard let version else { return try await SampleKitchen().week(after: nil) }
        for await _ in changes {
            return try await SampleKitchen(packs: version + 1).week(after: nil)
        }
        throw CancellationError()
    }

    func startOver() async throws {}
}

// Answers at once without a version, and never hears of a change, as a phone in the background.
private actor SleepingKitchen: KitchenService {
    private var packs = 0
    private var failsNext = false

    func order() { packs += 1 }
    func failNext() { failsNext = true }

    func week(after version: Int?) async throws -> Week {
        if version != nil { try await Task.sleep(for: .seconds(3600)) }
        if failsNext {
            failsNext = false
            throw URLError(.networkConnectionLost)
        }
        return try await SampleKitchen(packs: packs).week(after: nil)
    }

    func startOver() async throws {}
}

// Fails the first wait for a change, and from then on nothing changes.
private actor RecoveringKitchen: KitchenService {
    private var hasFailed = false

    func week(after version: Int?) async throws -> Week {
        if version != nil, !hasFailed {
            try await Task.sleep(for: .milliseconds(100))
            hasFailed = true
            throw URLError(.networkConnectionLost)
        }
        return try await SampleKitchen().week(after: version)
    }

    func startOver() async throws { throw URLError(.networkConnectionLost) }
}

private struct ClosedKitchen: KitchenService {
    func week(after version: Int?) async throws -> Week { throw URLError(.cannotConnectToHost) }
    func startOver() async throws { throw URLError(.cannotConnectToHost) }
}

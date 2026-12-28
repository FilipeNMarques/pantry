import Foundation
import Testing
@testable import Pantry

/// The round trip to the manager's own AI, up to the link that leaves the app.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct HandOverTests {
    private static let site = URL(string: "https://pantry.example")!

    private let links = SpyLinks()
    private let kitchen: Kitchen
    private let assistant: AIConnectAssistant
    private let handOver: HandOver
    private let order: AsyncStream<Void>.Continuation

    init() async throws {
        let (changes, change) = AsyncStream<Void>.makeStream()
        order = change
        let kitchen = Kitchen(service: OrderingKitchen(changes: changes))
        self.kitchen = kitchen
        assistant = AIConnectAssistant(url: Self.site, links: links) { "v1" }
        let settings = try #require(UserDefaults(suiteName: UUID().uuidString))
        handOver = HandOver(kitchen: kitchen, assistant: assistant, settings: settings)
        Task { await kitchen.follow() }
        while kitchen.week == nil { await Task.yield() }
    }

    private func goOutside() async throws {
        handOver.take(try #require(assistant.waysOutside.first))
        handOver.proceed()
        for await _ in links.opened { break }
    }

    private func anOrderLands() async {
        let before = kitchen.ordersLanded
        order.yield()
        while kitchen.ordersLanded == before { await Task.yield() }
    }

    @Test
    func `the first time explains the way, and the next ones go straight`() async throws {
        let way = try #require(assistant.waysOutside.first)
        handOver.take(way)
        #expect(handOver.explained == way)
        #expect(links.last == nil)
        handOver.proceed()
        #expect(handOver.explained == nil)
        for await _ in links.opened { break }
        handOver.take(way)
        #expect(handOver.explained == nil)
        for await _ in links.opened { break }
    }

    @Test
    func `not now opens nothing, and the next time explains again`() throws {
        let way = try #require(assistant.waysOutside.first)
        handOver.take(way)
        handOver.refuse()
        #expect(handOver.explained == nil)
        #expect(links.last == nil)
        handOver.take(way)
        #expect(handOver.explained == way)
    }

    @Test
    func `the browser gets the same kitchen and the question, in the part no server sees`() async throws {
        try await goOutside()
        let url = try #require(links.last)
        #expect(url.absoluteString.hasSuffix(
            "https://pantry.example?visitor=v1#aiconnect-draft=What%20runs%20out%20on%20Friday%3F%20Prepare%20the%20order."
        ))
        #if os(iOS)
        #expect(url.scheme == "x-safari-https")
        #endif
    }

    #if os(iOS)
    @Test
    func `TensorPass gets the same kitchen without the question`() async throws {
        let way = try #require(assistant.waysOutside.first { $0.kind == .app })
        #expect(await assistant.open(way, asking: kitchen.question))
        let url = try #require(links.last?.absoluteString)
        #expect(url.hasPrefix("https://tensorpass.app/open?url="))
        #expect(url.contains("visitor"))
        #expect(!url.contains("draft"))
    }
    #endif

    @Test
    func `coming back with an order says so, once`() async throws {
        try await goOutside()
        await anOrderLands()
        handOver.comeBack()
        #expect(kitchen.notice?.kind == .success)
        kitchen.notice = nil
        handOver.comeBack()
        #expect(kitchen.notice == nil)
    }

    @Test
    func `coming back with no order says nothing`() async throws {
        try await goOutside()
        handOver.comeBack()
        #expect(kitchen.notice == nil)
    }

    @Test
    func `an order with no trip outside says nothing`() async {
        await anOrderLands()
        handOver.comeBack()
        #expect(kitchen.notice == nil)
    }

    @Test
    func `a browser that does not open reads as an error, with what to do`() async throws {
        links.opens = false
        try await goOutside()
        while kitchen.notice == nil { await Task.yield() }
        #expect(kitchen.notice?.kind == .error)
        #expect(kitchen.notice?.message == assistant.waysOutside.first?.otherwise)
    }
}

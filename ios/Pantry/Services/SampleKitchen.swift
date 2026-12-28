#if DEBUG
import Foundation

struct SampleKitchen: KitchenService {
    var packs = 0

    func week(after version: Int?) async throws -> Week {
        if version != nil {
            try await Task.sleep(for: .seconds(3600))
        }
        let arrived = Double(packs * 5)
        return Week(
            version: packs,
            days: [
                .init(name: .wednesday, guests: 62), .init(name: .thursday, guests: 78),
                .init(name: .friday, guests: 134), .init(name: .saturday, guests: 142),
            ],
            ingredients: [
                .init(name: "Salmon", unit: "kg", onHand: 9, dish: "Grilled salmon", supplier: "Harbor Fish", levels: [
                    .init(day: .wednesday, needed: 3.1, left: 5.9), .init(day: .thursday, needed: 7, left: 2 + arrived),
                    .init(day: .friday, needed: 13.7, left: -4.7 + arrived), .init(day: .saturday, needed: 20.8, left: -11.8 + arrived),
                ]),
                .init(name: "Lemons", unit: "pcs", onHand: 160, dish: "Grilled salmon", supplier: "Green Valley", levels: [
                    .init(day: .wednesday, needed: 14, left: 146), .init(day: .thursday, needed: 31, left: 129),
                    .init(day: .friday, needed: 60, left: 100), .init(day: .saturday, needed: 92, left: 68),
                ]),
            ],
            tickets: packs > 0 ? [
                .init(supplier: "Harbor Fish", arrives: .thursday, lines: [
                    .init(ingredient: "Salmon", quantity: arrived, unit: "kg", price: arrived * 19),
                ], total: arrived * 19),
            ] : []
        )
    }

    func startOver() async throws {}
}
#endif

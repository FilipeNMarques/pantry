import Foundation

/// The days ahead in the restaurant: who is booked, what is in stock and what is on order.
///
/// A ``Level`` compares one ingredient with one day. Its need adds up every service from today through that day, and an
/// order counts from the day it arrives. When more is needed than there is, `left` goes below zero: the ingredient runs
/// out by that day. ``ingredients(on:)`` puts those first.
///
/// `version` counts the changes to the order, so the app can wait for the next one.
struct Week: Decodable, Equatable, Sendable {
    let version: Int
    let days: [Day]
    let ingredients: [Ingredient]
    let tickets: [Ticket]

    struct Day: Decodable, Equatable, Identifiable, Sendable {
        let name: Weekday
        let guests: Int

        var id: Weekday { name }
    }

    struct Level: Decodable, Equatable, Sendable {
        let day: Weekday
        let needed: Double
        let left: Double

        var isShort: Bool { left < 0 }

        // How much of the bar the amount beside it fills: what is missing of the need, or what is left of the stock.
        var share: Double {
            let whole = isShort ? needed : needed + left
            return whole > 0 ? abs(left) / whole : 0
        }
    }

    struct Ingredient: Decodable, Equatable, Identifiable, Sendable {
        let name: String
        let unit: String
        let onHand: Double
        let dish: String
        let supplier: String
        let levels: [Level]

        var id: String { name }

        func level(on day: Weekday) -> Level {
            levels.first { $0.day == day } ?? Level(day: day, needed: 0, left: onHand)
        }

        func amount(_ value: Double) -> String {
            value.amount(in: unit)
        }
    }

    struct Ticket: Decodable, Equatable, Identifiable, Sendable {
        let supplier: String
        let arrives: Weekday
        let lines: [Line]
        let total: Double

        var id: String { supplier }

        struct Line: Decodable, Equatable, Identifiable, Sendable {
            let ingredient: String
            let quantity: Double
            let unit: String
            let price: Double

            var id: String { ingredient }
        }
    }

    var sentTotal: Double {
        tickets.reduce(0) { $0 + $1.total }
    }

    func guests(on day: Weekday) -> Int {
        days.first { $0.name == day }?.guests ?? 0
    }

    func ingredients(on day: Weekday) -> [Ingredient] {
        let sorted = ingredients.sorted { $0.name < $1.name }
        return sorted.filter { $0.level(on: day).isShort } + sorted.filter { !$0.level(on: day).isShort }
    }

    func hasMoreOnOrder(than before: Week) -> Bool {
        let ordered = Dictionary(before.tickets.flatMap(\.lines).map { ($0.ingredient, $0.quantity) }, uniquingKeysWith: +)
        return tickets.flatMap(\.lines).contains { $0.quantity > ordered[$0.ingredient, default: 0] }
    }

    func shortages(on day: Weekday) -> Int {
        ingredients.count { $0.level(on: day).isShort }
    }
}

enum Weekday: String, Decodable, CaseIterable, Sendable {
    case wednesday = "Wednesday"
    case thursday = "Thursday"
    case friday = "Friday"
    case saturday = "Saturday"

    var name: String { rawValue }
}

import SwiftUI

/// Every order of the week, whichever day is selected: the stock is shared, and so are the orders.
struct TicketRail: View {
    let week: Week
    let isStacked: Bool

    // The screen's margin. On a phone the rail and its tickets run past it, to the edges.
    private static let margin = 20.0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading
                .padding(.bottom, 14)
            rail
                .padding(.horizontal, isStacked ? 0 : -Self.margin)
            if week.tickets.isEmpty {
                Text("Ask the assistant what runs out. It prepares the order, and you approve it.")
                    .font(.callout)
                    .foregroundStyle(.quiet)
                    .padding(.top, 16)
            } else if isStacked {
                VStack(spacing: 14) { list }
                    .padding(.horizontal, 14)
            } else {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 12) { list }
                        .padding(.horizontal, Self.margin)
                        .padding(.bottom, 10)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -Self.margin)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(week.tickets.isEmpty ? "No orders yet" : "Orders this week")
                    .contentTransition(.opacity)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !week.tickets.isEmpty {
                    // The digits roll with the week's own animation, which Reduce Motion turns off.
                    Text(week.sentTotal.dollars)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: week.sentTotal))
                        // An amount never breaks in two. The words beside it can.
                        .fixedSize()
                }
            }
            .font(.title3.bold())
            .foregroundStyle(.ink)
            if let first = week.tickets.first {
                Text("^[\(week.tickets.count) supplier](inflect: true), arriving \(first.arrives.name)")
                    .font(.footnote)
                    .foregroundStyle(.quiet)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var list: some View {
        ForEach(Array(week.tickets.enumerated()), id: \.element.id) { index, ticket in
            TicketView(ticket: ticket, delay: 0.35 + Double(index) * 0.18)
                .frame(width: isStacked ? nil : 220)
        }
    }

    private var rail: some View {
        Rectangle()
            .fill(Color(white: 0.72))
            .frame(height: 4)
            .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
            .zIndex(1)
            .accessibilityHidden(true)
    }
}

private struct TicketView: View {
    let ticket: Week.Ticket
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isPrinted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(ticket.supplier)
                    .font(.headline)
                Text("Arrives \(ticket.arrives.name)")
                    .font(.footnote)
            }
            Divider()
            ForEach(ticket.lines) { line in
                HStack {
                    Text("\(line.quantity.amount(in: line.unit)) \(line.ingredient)")
                    Spacer()
                    Text(line.price.dollars)
                }
                .font(.footnote.monospaced())
            }
            Divider()
            HStack {
                Text("Total")
                Spacer()
                Text(ticket.total.dollars)
            }
            .font(.footnote.monospaced().bold())
            Label("Approved by you", systemImage: "checkmark")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.basilGround)
        }
        .foregroundStyle(.ticketInk)
        .padding(16)
        .padding(.bottom, TornPaper.tooth)
        .environment(\.colorScheme, .light)
        .background {
            TornPaper()
                .fill(.ticket)
                .shadow(color: .black.opacity(0.16), radius: 3, y: 2)
        }
        .accessibilityElement(children: .combine)
        // On a phone the rail comes in with its first ticket, and a transition would run for the rail alone.
        .scaleEffect(y: isPrinted || reducesMotion ? 1 : 0.01, anchor: .top)
        .rotationEffect(.degrees(isPrinted || reducesMotion ? 0 : -4), anchor: .top)
        .onAppear {
            withAnimation(.spring(duration: 0.7, bounce: 0.4).delay(delay)) { isPrinted = true }
        }
    }
}

private struct TornPaper: Shape {
    static let tooth = 7.0

    func path(in rect: CGRect) -> Path {
        let teeth = max(1, (rect.width / (Self.tooth * 2)).rounded())
        let step = rect.width / teeth
        return Path { path in
            path.move(to: rect.origin)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - Self.tooth))
            for index in 0..<Int(teeth) {
                let edge = rect.maxX - Double(index) * step
                path.addLine(to: CGPoint(x: edge - step / 2, y: rect.maxY))
                path.addLine(to: CGPoint(x: edge - step, y: rect.maxY - Self.tooth))
            }
            path.closeSubpath()
        }
    }
}

#if DEBUG
#Preview {
    @Previewable @State var kitchen = Kitchen(service: SampleKitchen(packs: 1))
    VStack {
        if let week = kitchen.week {
            TicketRail(week: week, isStacked: true)
        }
    }
    .padding()
    .task { await kitchen.follow() }
}
#endif

import SwiftUI

/// The question of the day, with the two ways to an answer: the manager's own AI, outside the app, and the chat here.
struct AssistantBar: View {
    @Environment(Kitchen.self) private var kitchen
    @Environment(HandOver.self) private var handOver
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    let assistant: any Assistant
    let isRound: Bool
    let open: () -> Void

    var body: some View {
        Group {
            if isRound {
                Menu { ways } label: {
                    Image(systemName: "text.bubble.fill")
                        .font(.title3)
                        .foregroundStyle(.butter)
                        .frame(width: 56, height: 56)
                        .background(.ticketInk, in: .circle)
                }
                .accessibilityLabel(Text(question))
            } else {
                card
            }
        }
        // It stays over the stock, so past this size it would cover what the text is about.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
        .frame(maxWidth: isRound ? nil : 480)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(question)
                    .font(.headline)
                    .contentTransition(.identity)
                if let account = assistant.account {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(.green)
                            .frame(width: 8, height: 8)
                        Text("Connected to \(account)")
                            .opacity(0.85)
                    }
                    .font(.footnote)
                    .transition(.opacity)
                }
            }
            .accessibilityElement(children: .combine)
            // Side by side while the words fit on one line.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { ways }
                VStack(spacing: 10) { ways }
            }
            .buttonStyle(PressableStyle())
        }
        .animation(reducesMotion ? nil : .snappy, value: assistant.account)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.ticketInk, in: .rect(cornerRadius: 16))
        // In the dark the page is almost the same colour.
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.14)) }
    }

    // In the card and in the round button's menu, which draws them its own way.
    @ViewBuilder
    private var ways: some View {
        if let way = assistant.waysOutside.first {
            Button { handOver.take(way) } label: {
                Label("Ask My Own AI", systemImage: "arrow.up.forward.app")
                    .labelStyle(WayStyle())
                    .foregroundStyle(.ticketInk)
                    .background(.butter, in: .rect(cornerRadius: 10))
            }
            .accessibilityLabel(way.label)
            .accessibilityHint("Leaves Pantry with the question ready")
        }
        Button(action: open) {
            Label(assistant.account == nil ? "Free Answer" : "Ask Here", systemImage: "text.bubble")
                .labelStyle(WayStyle())
                .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.35)) }
        }
        .accessibilityHint("Opens the assistant")
    }

    // The question both buttons are about, short of the words that ask for the order.
    private var question: LocalizedStringKey {
        kitchen.shortDay.map { "What runs out on \($0.name)?" } ?? "Are we ready for \(kitchen.day.name)?"
    }
}

private struct WayStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
            configuration.title
                .lineLimit(1)
                .fixedSize()
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(.rect)
    }
}

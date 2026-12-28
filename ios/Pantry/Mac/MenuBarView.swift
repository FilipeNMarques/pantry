#if os(macOS)
import SwiftUI

struct MenuBarView: View {
    @Environment(Kitchen.self) private var kitchen
    @Environment(\.openWindow) private var openWindow
    @Binding var showsAssistant: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(kitchen.shortages > 0 ? "Short by \(kitchen.day.name)" : "\(kitchen.day.name) is covered")
                .font(.headline)
            if let week = kitchen.week {
                ForEach(week.ingredients(on: kitchen.day).filter { $0.level(on: kitchen.day).isShort }) { ingredient in
                    HStack {
                        Text(ingredient.name)
                        Spacer()
                        Text(ingredient.amount(-ingredient.level(on: kitchen.day).left))
                            .foregroundStyle(.tomato)
                            .monospacedDigit()
                    }
                }
            }
            Button {
                showsAssistant = true
                openWindow(id: "kitchen")
                NSApplication.shared.activate()
            } label: {
                Text("Ask the Assistant")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.tomatoGround)
            .controlSize(.large)
        }
        .padding(16)
        .frame(width: 260)
    }
}
#endif

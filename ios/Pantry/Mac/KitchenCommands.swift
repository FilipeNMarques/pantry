#if os(macOS)
import SwiftUI

struct KitchenCommands: Commands {
    @Bindable var kitchen: Kitchen
    let assistant: any Assistant
    let handOver: HandOver
    @Binding var showsAssistant: Bool

    var body: some Commands {
        CommandMenu("Kitchen") {
            Button(showsAssistant ? "Hide the Assistant" : "Ask the Assistant") { showsAssistant.toggle() }
                .keyboardShortcut("j")
            WaysOutside(assistant: assistant, handOver: handOver)
            Divider()
            ForEach(Array(Weekday.allCases.enumerated()), id: \.element) { index, day in
                Button(day.name) { kitchen.day = day }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")))
            }
            Divider()
            Button("Start the Week Over") { Task { await kitchen.startOver() } }
                .keyboardShortcut("r", modifiers: [.command, .shift])
        }
    }
}
#endif

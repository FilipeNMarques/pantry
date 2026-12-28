import SwiftUI

/// One button for each way to the manager's own AI, for a menu.
struct WaysOutside: View {
    let assistant: any Assistant
    let handOver: HandOver

    var body: some View {
        ForEach(assistant.waysOutside) { way in
            Button(way.label, systemImage: "arrow.up.forward.app") { handOver.take(way) }
        }
    }
}

/// The best way to the manager's own AI, under the chat, which covers the bar that offers it too.
struct OwnAIButton: View {
    @Environment(HandOver.self) private var handOver
    #if os(iOS)
    // The chat is a sheet here. It closes first, since the explanation is a sheet too.
    @Environment(\.dismiss) private var dismiss
    #endif
    let assistant: any Assistant

    var body: some View {
        if let way = assistant.waysOutside.first {
            Button {
                #if os(iOS)
                dismiss()
                #endif
                handOver.take(way)
            } label: {
                Label(way.label, systemImage: "arrow.up.forward.app")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.ticketInk)
                    .padding(.horizontal, 14)
                    .frame(minHeight: Self.height)
                    .background(.butter, in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(PressableStyle())
            .padding(.bottom, Self.margin)
        }
    }

    #if os(macOS)
    private static let height = 32.0
    private static let margin = 12.0
    #else
    private static let height = 44.0
    // The home indicator already keeps it off the edge.
    private static let margin = 0.0
    #endif
}

struct HandOverSheet: View {
    let way: WayOutside
    let handOver: HandOver
    @State private var height = 0.0

    var body: some View {
        #if os(macOS)
        content
            .presentationSizing(.fitted)
        #else
        // As tall as its words. The largest ones need more than the screen, so they scroll.
        ScrollView { content.onGeometryChange(for: Double.self) { $0.size.height } action: { height = $0 } }
            .scrollBounceBehavior(.basedOnSize)
            .presentationDetents([.height(height)])
            .presentationBackground(.paper)
        #endif
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Your own AI answers in \(way.place)")
                .font(.title.weight(.heavy).width(.condensed))
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 14) {
                step("arrow.up.forward.app", way.explanation)
                step("checkmark.circle", "Nothing is ordered until you approve it there.")
                step("arrow.uturn.backward", "Back in Pantry, the stock already counts the order.")
            }
            HStack(spacing: 12) {
                Button(action: handOver.refuse) {
                    Text("Not Now").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .keyboardShortcut(.cancelAction)
                Button(action: handOver.proceed) {
                    Text("Continue").frame(maxWidth: .infinity).foregroundStyle(.white)
                }
                .buttonStyle(.borderedProminent)
                .tint(.tomatoGround)
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .foregroundStyle(.ink)
        .padding(24)
        .frame(idealWidth: 420, maxWidth: 480, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        #if os(macOS)
        .background(.paper)
        #endif
    }

    private func step(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: symbol).foregroundStyle(.basil)
        }
    }
}

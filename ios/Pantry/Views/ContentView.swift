import SwiftUI

struct ContentView: View {
    @Environment(Kitchen.self) private var kitchen
    @Environment(HandOver.self) private var handOver
    #if os(macOS)
    // On a Mac the scene stays active behind another app's windows.
    @Environment(\.appearsActive) private var isInFront
    #else
    @Environment(\.scenePhase) private var scenePhase
    private var isInFront: Bool { scenePhase == .active }
    #endif
    let assistant: any Assistant
    @Binding var showsAssistant: Bool
    #if os(iOS)
    @State private var detent = PresentationDetent.large
    #endif

    var body: some View {
        content
            .tint(.tomato)
            // An order goes out while the manager reads the chat, so the hand feels it too.
            .sensoryFeedback(.success, trigger: kitchen.ordersLanded)
            .sensoryFeedback(.selection, trigger: kitchen.day)
            .sheet(item: Binding { handOver.explained } set: { if $0 == nil { handOver.refuse() } }) { way in
                HandOverSheet(way: way, handOver: handOver)
            }
            // The order may land before the manager is back, on a Mac, or right after, on a phone that was asleep.
            .onChange(of: isInFront) {
                if isInFront {
                    handOver.comeBack()
                    kitchen.catchUp()
                }
            }
            .onChange(of: kitchen.ordersLanded) { if isInFront { handOver.comeBack() } }
            // The page loads ahead of the first question, as the visitor the kitchen's first answer named.
            .onChange(of: kitchen.week == nil, initial: true) { _, isWaiting in
                if !isWaiting, !assistant.hasLoaded {
                    assistant.load()
                }
            }
    }

    #if os(macOS)
    private var content: some View {
        KitchenView(assistant: assistant, showsAssistant: $showsAssistant)
            .inspector(isPresented: $showsAssistant) {
                Group {
                    // The assistant loads after the kitchen, so until then it would only spin.
                    if kitchen.failure == nil {
                        AssistantView(assistant: assistant)
                    } else {
                        Color.paper.ignoresSafeArea()
                    }
                }
                .inspectorColumnWidth(min: 360, ideal: 420, max: 560)
            }
    }
    #else
    private var content: some View {
        KitchenView(assistant: assistant, showsAssistant: $showsAssistant)
            .sheet(isPresented: $showsAssistant) {
                AssistantView(assistant: assistant)
                    .presentationDetents([Self.half, .large], selection: $detent)
                    .presentationDragIndicator(.visible)
                    .presentationBackgroundInteraction(.enabled(upThrough: Self.half))
                    .presentationBackground(.paper)
                    .presentationCornerRadius(Self.corner)
                    // Over the page the sheet is the same paper, so it needs an edge.
                    .overlay {
                        if detent == Self.half {
                            RoundedRectangle(cornerRadius: Self.corner)
                                .strokeBorder(.line, lineWidth: 1.5)
                                .ignoresSafeArea()
                                .allowsHitTesting(false)
                        }
                    }
            }
            .onChange(of: showsAssistant) { detent = .large }
            // The sheet steps down as an order goes out, so the manager sees the stock rise behind the chat.
            .onChange(of: kitchen.ordersLanded) { detent = Self.half }
    }

    private static let half = PresentationDetent.fraction(0.45)
    private static let corner = 32.0
    #endif
}

#if DEBUG
#Preview {
    @Previewable @State var kitchen = Kitchen(service: SampleKitchen())
    let assistant = AIConnectAssistant(url: URL(string: "http://localhost:7107")!) { nil }
    ContentView(assistant: assistant, showsAssistant: .constant(false))
        .environment(kitchen)
        .environment(HandOver(kitchen: kitchen, assistant: assistant))
        .task { await kitchen.follow() }
}
#endif

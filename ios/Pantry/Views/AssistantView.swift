import SwiftUI

struct AssistantView: View {
    let assistant: any Assistant
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isTyping = false

    var body: some View {
        VStack(spacing: 8) {
            chat
            // The keyboard leaves room for the question alone.
            if !isTyping {
                OwnAIButton(assistant: assistant)
            }
        }
        .onGeometryChange(for: Bool.self) { $0.safeAreaInsets.bottom > 100 } action: { isTyping = $0 }
        .background(.paper)
    }

    private var chat: some View {
        ZStack {
            if !assistant.hasLoaded {
                loading
            } else {
                // The page pads for the bottom safe area itself (viewport-fit=cover), so the web view runs to the edge.
                AnyView(assistant.screen)
                    .ignoresSafeArea(.container, edges: .bottom)
                    .padding(.top, Self.topInset)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .top) {
            if assistant.hasLoaded, let notice = assistant.notice {
                NoticeBanner(notice: notice) { assistant.notice = nil }
                    .padding(.top, Self.topInset)
            }
        }
        .animation(reducesMotion ? nil : .spring(duration: 0.5, bounce: 0.3), value: assistant.notice)
    }

    @ViewBuilder
    private var loading: some View {
        if let notice = assistant.notice {
            ContentUnavailableView {
                Label(notice.title, systemImage: "wifi.exclamationmark")
            } description: {
                Text(notice.message)
            } actions: {
                Button("Try Again") { assistant.load() }
                    .foregroundStyle(.paper)
                    .buttonStyle(.borderedProminent)
            }
            .background(.paper)
        } else {
            ProgressView()
        }
    }

    #if os(macOS)
    private static let topInset = 0.0
    #else
    private static let topInset = 16.0
    #endif
}

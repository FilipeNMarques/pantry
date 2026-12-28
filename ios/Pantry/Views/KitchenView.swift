import SwiftUI

struct KitchenView: View {
    @Environment(Kitchen.self) private var kitchen
    let assistant: any Assistant
    @Binding var showsAssistant: Bool
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.verticalSizeClass) private var heightClass
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var width = 0.0
    @State private var position = ScrollPosition()

    private var isWide: Bool { width > 700 }
    // A phone on its side, where a full bar would cover the stock.
    private var isLow: Bool { heightClass == .compact }

    // On a phone the headline is the news, so a notice stands over the question. The chat's sheet would cover it there.
    #if os(macOS)
    private let hasNoticeBelow = false
    #else
    private var hasNoticeBelow: Bool { !showsAssistant }
    #endif

    var body: some View {
        if let week = kitchen.week {
            ScrollView {
                VStack(spacing: 0) {
                    // A sheet over the lower half leaves room for the headline and the tickets, and not for the days.
                    ServiceHeader(week: week, assistant: assistant, isWide: isWide, showsDays: !(showsAssistant && sizeClass == .compact))
                    details(of: week)
                        .padding(20)
                        // Room for the round button, so it covers no amount and no price.
                        .padding(.trailing, isLow ? 60 : 0)
                        .padding(.bottom, 12)
                        .frame(maxWidth: .infinity)
                        .background(Color.paper.padding(.trailing, -Self.scroller).ignoresSafeArea(edges: .horizontal))
                }
                .background(ground.padding(.trailing, -Self.scroller).ignoresSafeArea(edges: .horizontal))
            }
            #if os(macOS)
            // It clips at its content, which ends before the scroll bar. Its frame holds both.
            .scrollClipDisabled()
            .clipped()
            #endif
            .scrollPosition($position)
            .onChange(of: kitchen.ordersLanded) {
                withAnimation(reducesMotion ? nil : .smooth) { position.scrollTo(edge: .top) }
            }
            // Pulled past either end, the scroll view shows the colour of that end.
            .background {
                VStack(spacing: 0) {
                    ground
                    Color.paper
                }
                .ignoresSafeArea()
            }
            .safeAreaInset(edge: .bottom) {
                if !showsAssistant {
                    VStack(alignment: isLow ? .trailing : .center, spacing: 4) {
                        if hasNoticeBelow {
                            notice(from: .bottom)
                                // As the question under it: over the stock, larger words would cover what they are about.
                                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        }
                        AssistantBar(assistant: assistant, isRound: isLow) { showsAssistant = true }
                    }
                    .frame(maxWidth: .infinity, alignment: isLow ? .trailing : .center)
                    .padding(.top, 28)
                    .background {
                        if !isLow {
                            LinearGradient(colors: [.paper.opacity(0), .paper], startPoint: .top, endPoint: .center)
                                .ignoresSafeArea()
                                .allowsHitTesting(false)
                        }
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if !hasNoticeBelow, kitchen.notice != nil {
                    notice(from: .top)
                        .frame(maxWidth: .infinity)
                        .background { ground.ignoresSafeArea(edges: [.top, .horizontal]) }
                }
            }
            .animation(reducesMotion ? nil : .snappy, value: kitchen.notice)
            .animation(reducesMotion ? nil : .snappy, value: showsAssistant)
            .animation(reducesMotion ? nil : .spring(duration: 0.7, bounce: 0.2), value: week)
            .animation(reducesMotion ? nil : .snappy, value: kitchen.day)
            .onGeometryChange(for: Double.self) { $0.size.width } action: { width = $0 }
        } else if let failure = kitchen.failure {
            ContentUnavailableView {
                Label("The kitchen is out of reach", systemImage: "wifi.exclamationmark")
            } description: {
                Text(failure)
            } actions: {
                ProgressView("Trying again")
                    .controlSize(.small)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.paper.ignoresSafeArea())
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.paper)
        }
    }

    @ViewBuilder
    private func notice(from edge: Edge) -> some View {
        if let notice = kitchen.notice {
            // A warning lasts as long as what it warns of. The others can be put away.
            NoticeBanner(notice: notice, edge: edge, dismiss: notice.kind == .warning ? nil : { kitchen.notice = nil })
        }
    }

    // A Mac that always shows scroll bars keeps a column for them, and the colours of the page run under it.
    #if os(macOS)
    private static let scroller = NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)
    #else
    private static let scroller = 0.0
    #endif

    // The colour fades by itself. An animation on the whole screen would move the list for someone who asked for less motion.
    private var ground: some View {
        (kitchen.shortages > 0 ? Color.tomatoGround : .basilGround)
            .animation(.smooth(duration: 0.8), value: kitchen.shortages == 0)
    }

    @ViewBuilder
    private func details(of week: Week) -> some View {
        if isWide {
            HStack(alignment: .top, spacing: 32) {
                StockList(week: week)
                TicketRail(week: week, isStacked: true)
                    .frame(width: 280)
            }
        } else {
            VStack(spacing: 28) {
                if !week.tickets.isEmpty {
                    TicketRail(week: week, isStacked: false)
                        .transition(.opacity)
                }
                StockList(week: week)
            }
        }
    }
}

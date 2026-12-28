import SwiftUI

struct ServiceHeader: View {
    @Environment(Kitchen.self) private var kitchen
    @Environment(HandOver.self) private var handOver
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize = 42
    let week: Week
    let assistant: any Assistant
    let isWide: Bool
    let showsDays: Bool

    var body: some View {
        let layout = isWide ? AnyLayout(HStackLayout(alignment: .bottom, spacing: 32)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
        layout {
            headline
                .frame(maxWidth: .infinity, alignment: .leading)
                // Beside the menu on a phone. In a wide window the menu stands over the days.
                .padding(.trailing, isWide ? 0 : 52)
                .padding(.bottom, 24)
            if showsDays {
                DayTabs(week: week)
                    // Four days share the width of a phone, and past this size their words no longer fit.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(maxWidth: isWide ? 400 : 520)
                    .padding(.top, isWide ? 52 : 0)
                    .transition(.opacity)
            }
        }
        .overlay(alignment: .topTrailing) { menu }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var menu: some View {
        Menu {
            WaysOutside(assistant: assistant, handOver: handOver)
            Button("Start the Week Over", systemImage: "arrow.counterclockwise") {
                Task { await kitchen.startOver() }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.body.weight(.bold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(width: 34, height: 34)
                .background(.black.opacity(0.16), in: .circle)
                .frame(width: 44, height: 44, alignment: .trailing)
                .contentShape(.rect)
        }
        // On a Mac a menu looks like a pop-up button by default.
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("More")
    }

    private var headline: some View {
        ZStack(alignment: .leading) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: titleSize, weight: .heavy).width(.condensed))
                    .minimumScaleFactor(0.7)
                Text(detail)
                    .font(.body)
            }
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            .id(title)
            .transition(Self.takingTurns)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    // The old headline is gone before the new one shows, so the two are never read together.
    private static let takingTurns = AnyTransition.asymmetric(
        insertion: .opacity.animation(.easeOut(duration: 0.3).delay(0.2)),
        removal: .opacity.animation(.easeIn(duration: 0.2))
    )

    private var title: String {
        kitchen.shortages > 0
            ? String(localized: "\(kitchen.shortages) short for \(kitchen.day.name)")
            : String(localized: "\(kitchen.day.name) is covered")
    }

    private var detail: String {
        kitchen.shortages > 0
            ? week.ingredients(on: kitchen.day).prefix(kitchen.shortages).map(\.name).formatted(.list(type: .and))
            : String(localized: "Enough for all \(week.guests(on: kitchen.day)) guests")
    }
}

// The days as the tabs of a reservations book: the open day is cut from the same paper as the page below it.
private struct DayTabs: View {
    @Environment(Kitchen.self) private var kitchen
    @Namespace private var selection
    let week: Week

    private static let shape = UnevenRoundedRectangle(topLeadingRadius: 10, topTrailingRadius: 10)

    var body: some View {
        HStack(spacing: 4) {
            ForEach(week.days) { day in
                let isOpen = day.name == kitchen.day
                let shortages = week.shortages(on: day.name)
                Button {
                    kitchen.day = day.name
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text(day.name.name.prefix(3))
                                .font(.headline)
                            Spacer(minLength: 0)
                            if shortages > 0 {
                                Image(systemName: "exclamationmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(isOpen ? .tomato : .butter)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        Text("\(day.guests) guests")
                            .font(.caption.monospacedDigit())
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(isOpen ? Color.ink : .white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 10)
                    .matchedGeometryEffect(id: day.name, in: selection)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(day.name.name), \(day.guests) guests")
                .accessibilityValue(shortages > 0 ? "\(shortages) short" : "Covered")
                .accessibilityAddTraits(isOpen ? .isSelected : [])
            }
        }
        // One sheet of paper slides over the closed tabs and under the words. It reaches the page, so no line shows between.
        .background {
            Self.shape
                .fill(.paper)
                .padding(.bottom, -1)
                .matchedGeometryEffect(id: kitchen.day, in: selection, isSource: false)
        }
        .background {
            HStack(spacing: 4) {
                ForEach(week.days) { _ in Self.shape.fill(.black.opacity(0.16)) }
            }
        }
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(duration: 0.3, bounce: 0.5), value: configuration.isPressed)
    }
}

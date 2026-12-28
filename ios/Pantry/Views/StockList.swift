import SwiftUI

struct StockList: View {
    @Environment(Kitchen.self) private var kitchen
    let week: Week

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Stock after \(kitchen.day.name)'s service")
                .font(.title3.bold())
                .contentTransition(.identity)
                .foregroundStyle(.ink)
                .padding(.bottom, 8)
                .accessibilityAddTraits(.isHeader)
            ForEach(week.ingredients(on: kitchen.day)) { ingredient in
                StockRow(ingredient: ingredient, level: ingredient.level(on: kitchen.day))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Rows take their new place at once, so none crosses another. The amounts and the bars still move.
        .animation(nil, value: week.ingredients(on: kitchen.day).map(\.name))
    }
}

private struct StockRow: View {
    let ingredient: Week.Ingredient
    let level: Week.Level
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isOpen = false
    @State private var isHovered = false

    var body: some View {
        Button {
            withAnimation(reducesMotion ? nil : .snappy) { isOpen.toggle() }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
                layout {
                    Text(ingredient.name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(level.isShort ? "\(ingredient.amount(-level.left)) short" : "\(ingredient.amount(level.left)) left")
                        .font(.callout.weight(level.isShort ? .bold : .regular).monospacedDigit())
                        .foregroundStyle(level.isShort ? .tomato : .quiet)
                        .contentTransition(.numericText(value: level.left))
                }
                LevelBar(level: level)
                if isOpen {
                    Text("""
                    \(ingredient.dish). \(ingredient.amount(ingredient.onHand)) on hand, \
                    \(ingredient.amount(level.needed)) needed. From \(ingredient.supplier).
                    """)
                    .font(.footnote)
                    .foregroundStyle(.quiet)
                    .multilineTextAlignment(.leading)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .animation(reducesMotion ? nil : .smooth, value: level)
            .padding(12)
            .background(.line.opacity(isHovered || isOpen ? 0.45 : 0), in: .rect(cornerRadius: 10))
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .padding(.horizontal, -12)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.15)) { isHovered = hovering }
        }
        .accessibilityHint(isOpen ? "Hides the details" : "Shows the details")
    }
}

private struct LevelBar: View {
    let level: Week.Level

    var body: some View {
        Rectangle()
            .fill(level.isShort ? AnyShapeStyle(.tomato.opacity(0.22)) : AnyShapeStyle(.line))
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    fill(.tomato, showing: level.isShort, in: proxy.size.width)
                    fill(.basil, showing: !level.isShort, in: proxy.size.width)
                }
            }
            .frame(height: 4)
            .accessibilityHidden(true)
    }

    // What is missing shrinks away first, and then the stock fills in.
    private func fill(_ color: Color, showing isShowing: Bool, in width: Double) -> some View {
        Rectangle()
            .fill(color)
            .frame(width: isShowing ? max(4, width * level.share) : 0)
            .animation(isShowing ? .smooth.delay(0.35) : .easeIn(duration: 0.35), value: isShowing)
    }
}

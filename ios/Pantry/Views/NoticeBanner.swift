import SwiftUI

struct NoticeBanner: View {
    let notice: Notice
    var edge = Edge.top
    var dismiss: (() -> Void)?
    @State private var hasAppeared = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(color)
                .symbolEffect(.bounce, value: notice)
            VStack(alignment: .leading, spacing: 2) {
                Text(notice.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(.ink)
                Text(notice.message)
                    .font(.footnote)
                    .foregroundStyle(.quiet)
            }
            Spacer(minLength: 0)
            if let dismiss {
                Button("Dismiss", systemImage: "xmark", action: dismiss)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.quiet)
                    .frame(width: 44, height: 44)
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, dismiss == nil ? 16 : 4)
        .padding(.vertical, 8)
        .background(.paper, in: .rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(color.opacity(0.35)) }
        .shadow(color: .black.opacity(0.14), radius: 8, y: 3)
        .frame(maxWidth: 480)
        .padding(12)
        .transition(.move(edge: edge).combined(with: .opacity))
        .sensoryFeedback(trigger: hasAppeared) { feedback }
        .onAppear {
            hasAppeared = true
            AccessibilityNotification.Announcement("\(notice.title). \(notice.message)").post()
        }
        .task(id: notice) {
            guard let dismiss, let stay else { return }
            try? await Task.sleep(for: stay)
            if !Task.isCancelled {
                dismiss()
            }
        }
    }

    // An error stays until it is read.
    private var stay: Duration? {
        switch notice.kind {
        case .success: .seconds(4)
        case .warning: .seconds(6)
        case .error: nil
        }
    }

    private var symbol: String {
        switch notice.kind {
        case .success: "checkmark.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .error: "xmark.octagon.fill"
        }
    }

    private var color: Color {
        switch notice.kind {
        case .success: .basil
        case .warning: .orange
        case .error: .tomato
        }
    }

    private var feedback: SensoryFeedback {
        switch notice.kind {
        case .success: .success
        case .warning: .warning
        case .error: .error
        }
    }
}

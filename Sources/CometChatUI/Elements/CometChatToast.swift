import SwiftUI

// The Kit's toast, pure — Android's `Toast`, in v5's `CometChatToast` look (v5
// `Components/Shared/Views/Toast/CometChatToast.swift`, `CometChatToastStyle.swift`):
// a light-on-dark pill, 16 pt above the bottom, announced to VoiceOver. Shared by the
// media viewers' "Downloading" and the composer.

/// The toast pill. Fixed light-on-dark in both appearances, as v5's.
public struct CometChatToastView: View {
    private let message: String
    @ScaledMetric(relativeTo: .subheadline) private var fontSize: CGFloat = 14

    /// v5's `CometChatTheme.toastBackground`, #0A0D12 in both modes.
    static let background = Color(red: 10 / 255, green: 13 / 255, blue: 18 / 255)

    public init(message: String) { self.message = message }

    public var body: some View {
        Text(message)
            .font(.system(size: fontSize, weight: .regular))
            .foregroundStyle(Color.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 8).fill(Self.background))
            .shadow(color: Self.background.opacity(0.04), radius: 6, x: 0, y: 4)
            .frame(maxWidth: 256)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(message)
            .accessibilityIdentifier("cometchat.toast")
    }
}

extension View {
    /// Shows `message` as a toast at the bottom, announces it to VoiceOver and clears the
    /// binding after its duration. Setting a new message replaces the one showing.
    public func cometChatToast(_ message: Binding<CometChatToastMessage?>) -> some View {
        modifier(CometChatToastModifier(message: message))
    }
}

extension EnvironmentValues {
    /// How a toast is announced. Tests replace it; the default posts a VoiceOver
    /// announcement.
    @Entry package var cometChatToastAnnouncer: @MainActor @Sendable (String) -> Void = { text in
        AccessibilityNotification.Announcement(text).post()
    }
}

struct CometChatToastModifier: ViewModifier {
    @Binding var message: CometChatToastMessage?
    @Environment(\.cometChatToastAnnouncer) private var announce

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let current = message {
                    CometChatToastView(message: current.text)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                        .allowsHitTesting(false)   // decoration: never block what is beneath
                        .transition(.opacity)
                        .task(id: current.id) {
                            announce(current.text)
                            try? await Task.sleep(for: .seconds(current.duration))
                            guard !Task.isCancelled, message?.id == current.id else { return }
                            message = nil
                        }
                }
            }
            .animation(.easeInOut(duration: 0.25), value: message?.id)
    }
}

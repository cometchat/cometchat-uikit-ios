import SwiftUI

// The call screen's chrome — everything the Kit draws there. The call itself is a `UIView`
// the Core store owns and the connected layer places under this; this module never touches it
// (CometChatUI.md §4).
//
//   · connecting — the style's background with a spinner, covering the not-yet-joined view
//   · joined     — nothing: the Calls SDK draws the call, and its touches pass through
//   · failed     — the background and "Call failed"; the connected layer reports the error and
//                  dismisses (plan D16), so a join never spins forever (CA40)
//   · ended      — the background alone, while the connected layer takes the screen down

public struct OngoingCallChrome: View {
    let state: OngoingCallState
    let style: CometChatOngoingCallStyle

    public init(state: OngoingCallState, style: CometChatOngoingCallStyle = .init()) {
        self.state = state; self.style = style
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var resolved: ResolvedOngoingCallStyle {
        ResolvedOngoingCallStyle(style, theme: theme, colorScheme: colorScheme)
    }

    /// What the chrome draws for a state — a test seam, since a built view cannot be read back.
    enum Layer: Equatable { case connecting, nothing, failure, cover }

    /// What VoiceOver reads for the chrome: Compose's spinner description (WS-07 OG-9).
    var accessibilityText: String? {
        layer == .connecting ? CometChatStrings.a11yConnectingToCall : nil
    }

    var layer: Layer {
        switch state {
        case .connecting: .connecting
        case .joined:     .nothing
        case .failed:     .failure
        case .ended:      .cover
        }
    }

    public var body: some View {
        let s = resolved
        ZStack {
            switch layer {
            case .nothing:
                Color.clear
            case .connecting:
                s.backgroundColor.ignoresSafeArea()
                ProgressView()
                    .controlSize(.large)
                    .tint(s.progressIndicatorColor)
                    .accessibilityLabel(accessibilityText ?? "")
                    .accessibilityIdentifier("cometchat.ongoingCall.connecting")
            case .failure:
                s.backgroundColor.ignoresSafeArea()
                Text(CometChatStrings.outgoingCallFailed)
                    .font(s.failureTextFont).foregroundStyle(s.failureTextColor)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .accessibilityIdentifier("cometchat.ongoingCall.failed")
            case .cover:
                s.backgroundColor.ignoresSafeArea()
            }
        }
        // Over a joined call the chrome is not there at all, for touches as for VoiceOver.
        .allowsHitTesting(layer != .nothing)
        .accessibilityHidden(layer == .nothing)
        .modifier(OngoingCallContainerBorder(color: s.strokeColor, width: s.strokeWidth, radius: s.cornerRadius))
    }
}

/// The connected call screen's root (WS-07): the style's background behind the Calls SDK's view —
/// which the joined chrome leaves clear (OG-7) — and the container's corners and stroke around the
/// whole screen, not only the chrome (OG-6), as UIKit's and Compose's Card do. Its label is
/// Compose's "Ongoing call" (OG-9).
package struct OngoingCallScreenFrame: ViewModifier {
    let style: CometChatOngoingCallStyle
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    package init(style: CometChatOngoingCallStyle) { self.style = style }

    package func body(content: Content) -> some View {
        let s = ResolvedOngoingCallStyle(style, theme: theme, colorScheme: colorScheme)
        content
            .background(s.backgroundColor.ignoresSafeArea())
            .modifier(OngoingCallContainerBorder(color: s.strokeColor, width: s.strokeWidth, radius: s.cornerRadius))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(CometChatStrings.a11yOngoingCall)
    }
}

/// Compose's container stroke and corner radius. Nothing by default.
private struct OngoingCallContainerBorder: ViewModifier {
    let color: Color
    let width: CGFloat
    let radius: CGFloat

    func body(content: Content) -> some View {
        if width > 0 || radius > 0 {
            content
                .clipShape(RoundedRectangle(cornerRadius: radius))
                .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(color, lineWidth: width))
        } else {
            content
        }
    }
}

// MARK: - Previews

#Preview("Ongoing call — connecting, failed") {
    VStack(spacing: 0) {
        OngoingCallChrome(state: .connecting)
        OngoingCallChrome(state: .failed(CometChatError(code: "x", message: "x")))
    }
}

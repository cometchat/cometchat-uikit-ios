import SwiftUI

// The outgoing-call screen, pure: a function of an `OutgoingCallState` and the callee. No SDK,
// no store, no timer — the connected screen owns those — so every state of plan §4 renders in
// the storybook.
//
// The look is iOS v5's `CometChatOutgoingCall` (V5OC:150-210; gaps.md CX12): `background3`
// edge to edge, the name 80 below the safe area, the status line 5 under it, a 120-pt avatar
// centred in a 150-pt box 40 lower, and a 54-pt round end button centred in a 100-pt box 80
// above the screen's bottom (10 in a compact height). No bar, no glass — it is a call screen,
// not list chrome (CometChatUI.md §3).

public struct CometChatOutgoingCall: View {

    let state: OutgoingCallState
    let callee: ChatCallParty
    let kind: CallKind
    let style: CometChatOutgoingCallStyle
    let titleView: ((ChatCallParty) -> AnyView)?
    let subtitleView: ((OutgoingCallState) -> AnyView)?
    let avatarView: ((ChatCallParty) -> AnyView)?
    let endCallView: ((OutgoingCallState) -> AnyView)?
    let onEndCallClick: (() -> Void)?

    /// - Parameters:
    ///   - callee: who is being called — the name and the avatar.
    ///   - kind: voice or video. Neither v5 nor Android draws it; VoiceOver reads it.
    ///   - titleView / subtitleView / avatarView: replace the name, the status line, the avatar.
    ///   - endCallView: replaces the end button's look. It stays the end button: a tap on it
    ///     ends the call, and it is disabled whenever the default one is (ledger CA34).
    ///   - onEndCallClick: the end button's action. It fires only while the callee rings —
    ///     before that there is no call to withdraw, after it the call is over (CA58) — and once
    ///     per call: the first tap disables the button, as Android's does (KO:394-399).
    public init(
        state: OutgoingCallState,
        callee: ChatCallParty,
        kind: CallKind = .voice,
        style: CometChatOutgoingCallStyle = .init(),
        titleView: ((ChatCallParty) -> AnyView)? = nil,
        subtitleView: ((OutgoingCallState) -> AnyView)? = nil,
        avatarView: ((ChatCallParty) -> AnyView)? = nil,
        endCallView: ((OutgoingCallState) -> AnyView)? = nil,
        onEndCallClick: (() -> Void)? = nil
    ) {
        self.state = state; self.callee = callee; self.kind = kind; self.style = style
        self.titleView = titleView; self.subtitleView = subtitleView
        self.avatarView = avatarView; self.endCallView = endCallView
        self.onEndCallClick = onEndCallClick
    }

    /// Which call the end button was tapped for — kept across the screen's rebuilds.
    @State private var endTap = EndTapLatch()

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var resolved: ResolvedOutgoingCallStyle {
        ResolvedOutgoingCallStyle(style, theme: theme, colorScheme: colorScheme)
    }

    /// The status line, from Core's text mapper. `nil` once there is nothing to say.
    var statusLine: String? { CallLogsText.outgoingStatus(state.statusText) }

    /// The end button is live only while the callee rings (`OutgoingCallState.canCancel`):
    /// a second tap after a cancel finds the state ended and does nothing (CA58). And only until
    /// it is tapped for this call: Android disables it first, on every tap (KO:394-399), so a
    /// host's `onEndCallClick` runs once. A new call on the same screen (CA56) starts it live.
    var isEndButtonEnabled: Bool { endTap.isLive(state) }

    /// What the end button does.
    func endCall() {
        guard endTap.tap(state) else { return }
        onEndCallClick?()
    }

    /// The end button's 54-pt circle, and the point size of v5's glyph in it: an unconfigured
    /// symbol on a `UIButton` draws at its natural 17 pt (V5OC:65-66, 257).
    static let endButtonDiameter: CGFloat = 54
    static let endGlyphPointSize: CGFloat = 17

    public var body: some View {
        let s = resolved
        ZStack {
            s.backgroundColor.ignoresSafeArea()

            VStack(spacing: 0) {
                title(s).padding(.top, 80)
                subtitle(s).padding(.top, 5)
                avatar(s)
                    .frame(width: 150, height: 150)
                    .padding(.top, 40)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                endButton(s)
                    .frame(width: 100, height: 100)
                    .padding(.bottom, verticalSizeClass == .compact ? 10 : 80)
            }
            // v5 pins the button to the screen's bottom, not the safe area's.
            .ignoresSafeArea(.container, edges: .bottom)
        }
        .modifier(OutgoingCallContainerBorder(color: s.strokeColor, width: s.strokeWidth, radius: s.cornerRadius))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cometchat.outgoingCall")
    }

    @ViewBuilder private func title(_ s: ResolvedOutgoingCallStyle) -> some View {
        if let titleView { titleView(callee) } else {
            Text(callee.name)
                .font(s.titleFont).foregroundStyle(s.titleColor)
                .multilineTextAlignment(.center)
                // Two lines, then smaller rather than cut: a long name at AX5 still reads whole.
                .lineLimit(2).minimumScaleFactor(0.5)
                .accessibilityAddTraits(.isHeader)
                .accessibilityValue(kind == .video ? CometChatStrings.videoCallLabel
                                                   : CometChatStrings.voiceCallLabel)
                .accessibilityIdentifier("cometchat.outgoingCall.title")
        }
    }

    @ViewBuilder private func subtitle(_ s: ResolvedOutgoingCallStyle) -> some View {
        if let subtitleView { subtitleView(state) } else if let statusLine {
            Text(statusLine)
                .font(s.subtitleFont).foregroundStyle(s.subtitleColor)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("cometchat.outgoingCall.status")
        }
    }

    @ViewBuilder private func avatar(_ s: ResolvedOutgoingCallStyle) -> some View {
        if let avatarView { avatarView(callee) } else {
            CometChatAvatar(title: callee.name, url: callee.avatarURL, size: s.avatarSize,
                            backgroundColor: s.avatarBackground, textColor: s.avatarTextColor,
                            font: s.avatarFont)
        }
    }

    private func endButton(_ s: ResolvedOutgoingCallStyle) -> some View {
        Button(action: endCall) {
            if let endCallView {
                endCallView(state)
            } else {
                Circle()
                    .fill(s.endCallButtonBackgroundColor)
                    .frame(width: Self.endButtonDiameter, height: Self.endButtonDiameter)
                    .overlay {
                        Group {
                            if s.endCallIconIsSymbol {
                                s.endCallIcon.font(.system(size: Self.endGlyphPointSize))
                            } else {
                                // A host's image at its own size, as v5 and UIKit draw it (OC-3).
                                s.endCallIcon
                            }
                        }
                        .foregroundStyle(s.endCallIconTint)
                    }
            }
        }
        .buttonStyle(.plain)
        .disabled(!isEndButtonEnabled)
        .accessibilityLabel(CometChatStrings.a11yEndCall)
        .accessibilityIdentifier("cometchat.outgoingCall.end")
    }
}

/// Compose's container stroke and corner radius. Nothing by default, as on v5.
private struct OutgoingCallContainerBorder: ViewModifier {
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

#Preview("Outgoing call — ringing") {
    CometChatOutgoingCall(state: .ringing(sessionID: "s", remoteConnected: true),
                          callee: ChatCallParty(id: "alice", name: "Alice Kim"))
}

/// The call the end button was last tapped for (OC-1). A class in `@State`, so the tap survives
/// the screen's rebuilds; observed, so the button redraws disabled.
@MainActor
@Observable
final class EndTapLatch {
    private(set) var session: String?

    /// Ringing, and not yet tapped for this call.
    func isLive(_ state: OutgoingCallState) -> Bool { state.canCancel && session != state.sessionID }

    /// A tap: `true` when it may act, and then the button is spent for this call.
    func tap(_ state: OutgoingCallState) -> Bool {
        guard isLive(state) else { return false }
        session = state.sessionID
        return true
    }
}

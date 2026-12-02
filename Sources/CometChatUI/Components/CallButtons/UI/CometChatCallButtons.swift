import SwiftUI

/// **The pure call buttons** — voice and video, "bring your own data".
///
/// Renders from values alone: no SDK, no call. The connected component in
/// `CometChatSwiftUI` owns the store that starts the call and renders this.
///
/// Behaviour is Android **Compose**'s (`CometChatCallButtons.kt:65-257` on
/// dev-v6): a row of up to two buttons `marginBetweenButtons` apart; each is an
/// optional icon, then — 4pt later — an optional label, inside `buttonPadding`, on a
/// rounded background with a stroke drawn only above zero. The label shows only when
/// `hideButtonText` is off **and** there is text. The look is v5's.
public struct CometChatCallButtons: View {

    // Data
    let user: ChatUser?
    let group: ChatGroup?
    // Style
    let style: CometChatCallButtonsStyle
    // Visibility — Compose's `*Visibility` integers as `hide*` flags (master F6)
    let hideVoiceCallButton: Bool
    let hideVideoCallButton: Bool
    let hideButtonText: Bool
    let hideButtonIcon: Bool
    // Text
    let voiceButtonText: String?
    let videoButtonText: String?
    // Callbacks — Compose's (User?, Group?) shape, over value types
    let onVoiceCallClick: ((ChatUser?, ChatGroup?) -> Void)?
    let onVideoCallClick: ((ChatUser?, ChatGroup?) -> Void)?

    public init(
        user: ChatUser? = nil,
        group: ChatGroup? = nil,
        style: CometChatCallButtonsStyle = .init(),
        hideVoiceCallButton: Bool = false,
        hideVideoCallButton: Bool = false,
        voiceButtonText: String? = nil,
        videoButtonText: String? = nil,
        hideButtonText: Bool = true,
        hideButtonIcon: Bool = false,
        onVoiceCallClick: ((ChatUser?, ChatGroup?) -> Void)? = nil,
        onVideoCallClick: ((ChatUser?, ChatGroup?) -> Void)? = nil
    ) {
        self.user = user; self.group = group; self.style = style
        self.hideVoiceCallButton = hideVoiceCallButton; self.hideVideoCallButton = hideVideoCallButton
        self.voiceButtonText = voiceButtonText; self.videoButtonText = videoButtonText
        self.hideButtonText = hideButtonText; self.hideButtonIcon = hideButtonIcon
        self.onVoiceCallClick = onVoiceCallClick; self.onVideoCallClick = onVideoCallClick
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    enum Metrics {
        static let iconToText: CGFloat = 6       // v5 `CometChatButton.swift:112`: the label under the icon
        static let v5GlyphPointSize: CGFloat = 17
        static let v5GlyphHeight: CGFloat = 22   // v5's measured button height
    }

    public var body: some View {
        let s = ResolvedCallButtonsStyle(style, theme: theme, colorScheme: colorScheme)
        HStack(spacing: s.marginBetweenButtons) {
            if !hideVoiceCallButton {
                button(s.voice, text: voiceButtonText, label: CometChatStrings.voiceCall,
                       id: "cometchat.callButtons.voice") { onVoiceCallClick?(user, group) }
            }
            if !hideVideoCallButton {
                button(s.video, text: videoButtonText, label: CometChatStrings.videoCall,
                       id: "cometchat.callButtons.video") { onVideoCallClick?(user, group) }
            }
        }
    }

    private func button(_ s: ResolvedCallButtonStyle, text: String?, label: String, id: String,
                        action: @escaping () -> Void) -> some View {
        let showText = !hideButtonText && !(text ?? "").isEmpty
        return Button(action: action) {
            VStack(spacing: Metrics.iconToText) {
                if !hideButtonIcon { glyph(s) }
                if showText, let text {
                    Text(text).font(s.textStyle).foregroundStyle(s.textColor)
                }
            }
            .padding(s.buttonPadding)
            .background(RoundedRectangle(cornerRadius: s.cornerRadius).fill(s.backgroundColor))
            .overlay {
                if s.strokeWidth > 0 {
                    RoundedRectangle(cornerRadius: s.cornerRadius)
                        .strokeBorder(s.strokeColor, lineWidth: s.strokeWidth)
                }
            }
            .cometChatMinimumHitArea()
        }
        .buttonStyle(.plain)
        // Compose sets the content description on the whole button, so a visible
        // label is not what is spoken — copied.
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    @ViewBuilder private func glyph(_ s: ResolvedCallButtonStyle) -> some View {
        if let size = s.iconSize {
            s.icon.resizable().scaledToFit().frame(width: size, height: size)
                .foregroundStyle(s.iconTint)
        } else {
            s.icon.font(.system(size: Metrics.v5GlyphPointSize))
                .frame(minHeight: Metrics.v5GlyphHeight)
                .foregroundStyle(s.iconTint)
        }
    }
}

#Preview("Call buttons") {
    VStack(spacing: 24) {
        CometChatCallButtons()
        CometChatCallButtons(hideVideoCallButton: true)
        CometChatCallButtons(voiceButtonText: "Voice", videoButtonText: "Video", hideButtonText: false)
    }
    .padding()
}

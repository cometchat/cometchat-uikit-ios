import SwiftUI

/// What the default send button shows and whether it takes a tap — Compose's
/// `DefaultSendButton` logic (SEND:57-88), as a value so it is unit-testable.
///
/// | state | background | icon | tappable |
/// |---|---|---|---|
/// | generating | active | stop | **no** (SEND:75-81; android-bugs #47) |
/// | active, agent chat | active | arrow up | yes |
/// | active | active | send | yes |
/// | inactive, agent chat | inactive | arrow up | no |
/// | inactive | inactive | send | no |
public struct SendButtonAppearance: Equatable, Sendable {

    /// Which glyph the button draws.
    public enum Icon: Equatable, Sendable {
        /// `sendButtonActiveIcon` when active, `sendButtonInactiveIcon` when not — both v5's
        /// `cc-send` by default.
        case send
        /// `sendButtonStopIcon`, while an agent is generating.
        case stop
        /// The fixed agent-chat arrow (`cometchat_ic_arrow_narrow_up`, SEND:68).
        case agentArrow
    }

    /// What VoiceOver reads for the button.
    public enum Description: Equatable, Sendable {
        /// The stop state, the active button and the inactive button, in that order.
        case generating, send, disabled
    }

    /// The glyph to draw.
    public let icon: Icon
    /// `sendButtonActiveBackgroundColor` when true, else the inactive one.
    public let usesActiveBackground: Bool
    /// Whether a tap reaches `onClick` — only when active and not generating.
    public let isClickable: Bool
    /// The accessibility label to use.
    public let description: Description

    /// Resolves the appearance from the button's three inputs.
    public init(isActive: Bool, isAIGenerating: Bool, isAgentChat: Bool) {
        usesActiveBackground = isAIGenerating || isActive
        icon = isAIGenerating ? .stop : (isAgentChat ? .agentArrow : .send)
        isClickable = isAIGenerating ? false : isActive
        description = isAIGenerating ? .generating : (isActive ? .send : .disabled)
    }
}

/// The send button — Compose's `DefaultSendButton` (SEND:46-121) with v5's look: a
/// 32 pt circle holding v5's `cc-send` at its own 17 × 14
/// (`CometChatCompactMessageComposer.swift:155-160, 714`).
///
/// - **Agent chat** (state 30): the fixed `arrow.up` — Compose's
///   `cometchat_ic_arrow_narrow_up` (SEND:66-70) — in v5's agentic colours: a `neutral50`
///   arrow on `neutral900`, or on `neutral300` with nothing to send, unless the send
///   button's colours are set (CMCS:127-130).
/// - **Generating** (state 24): `sendButtonStopIcon` — Android's stop, filling the circle —
///   on the active background, and the button takes **no tap** — there is no interrupt
///   (SEND:75-81, 90-96; android-bugs #47). VoiceOver reads "AI is generating", dimmed.
public struct DefaultSendButton: View {
    let isActive: Bool
    let isAIGenerating: Bool
    let isAgentChat: Bool
    let style: ResolvedComposerStyle
    let onClick: () -> Void

    /// Creates the send button.
    ///
    /// - Parameters:
    ///   - isActive: The composer has something to send; picks the active background and
    ///     allows the tap.
    ///   - isAIGenerating: An agent reply is streaming: the stop icon, and no tap.
    ///   - isAgentChat: The receiver is an agent: the fixed arrow instead of the send icon.
    ///   - style: The composer's resolved style, for the icons and colours.
    public init(isActive: Bool = false, isAIGenerating: Bool = false, isAgentChat: Bool = false,
                style: ResolvedComposerStyle, onClick: @escaping () -> Void = {}) {
        self.isActive = isActive; self.isAIGenerating = isAIGenerating
        self.isAgentChat = isAgentChat; self.style = style; self.onClick = onClick
    }

    /// A 32 pt circle holding the glyph.
    public var body: some View {
        let a = SendButtonAppearance(isActive: isActive, isAIGenerating: isAIGenerating,
                                     isAgentChat: isAgentChat)
        let agent = a.icon == .agentArrow
        Button {
            if a.isClickable { onClick() }
        } label: {
            ComposerGlyph(image: icon(a.icon), tint: agent ? style.agentSendIconTint : style.sendButtonIconTint,
                          box: 32, symbolFont: Self.glyphFont(a.icon))
                .modifier(SendDiscSurface(style: style, fill: Self.tint(a, agent: agent, style: style),
                                          isInteractive: a.isClickable))
                .contentShape(Circle())
        }
        // Not `.plain`: a disabled plain button fades its label, which drew the inactive and
        // stop backgrounds at partial strength. Compose's `Box` background and `Icon` tint
        // are explicit, so `IconButton(enabled = false)` dims neither (SEND:77-122).
        .buttonStyle(UndimmedButtonStyle())
        .disabled(!a.isClickable)
        .accessibilityLabel(label(a.description))
        .accessibilityIdentifier("cometchat.composer.send")
    }

    /// A symbol glyph's size and weight — an asset draws at its own size, and one larger
    /// than the circle is fitted to it (the stop). The agent-chat arrow is drawn as v5
    /// draws it — the unconfigured `arrow.up` symbol a `UIButton` shows, 17 pt regular
    /// (`CometChatCompactMessageComposer.swift:857-862`); a custom send or stop symbol gets
    /// 15 pt semibold. v5's four `agentic…` style properties are not carried — Compose
    /// reuses the send button's (SEND:58-73); their v5 values are the defaults.
    static func glyphFont(_ icon: SendButtonAppearance.Icon) -> Font {
        switch icon {
        case .agentArrow: .system(size: 17, weight: .regular)
        case .send, .stop: .system(size: 15, weight: .semibold)
        }
    }

    /// The glass tint for the disc: the fill the opaque v5 disc draws in the same state.
    ///
    /// Ashfaq, 2026-10-06: keep the glass and tint it. The tint is the **same style property the
    /// opaque v5 disc fills itself with** — `sendButtonActiveBackgroundColor` or
    /// `sendButtonInactiveBackgroundColor`, or the `agentSend…` pair in an agent chat — so a
    /// customer who themes the send button still sees their colour on the glass path. Master plan
    /// §4 allows exactly this and nothing more: "glass can be tinted, not restyled".
    ///
    /// **Both** states are tinted (ENG-40642). The inactive disc used to take plain glass, on the
    /// reasoning that untinted-versus-tinted was the enabled/disabled distinction; over a pale
    /// conversation in light mode that left a white glyph on a clear circle, which QA read as the
    /// wrong disabled colour. v5 separates the two states by their fills — `primary` and
    /// `neutral300` — and tinting each with its own fill carries exactly that distinction onto
    /// glass. The stop state takes the active tint, because `usesActiveBackground` is true while
    /// an agent is generating; that it takes no tap is carried by the material staying
    /// non-interactive.
    /// `static`, like ``glyphFont(_:)``, so the rule is a value the tests can read rather than
    /// something only a rendered view knows.
    static func tint(_ a: SendButtonAppearance, agent: Bool, style: ResolvedComposerStyle) -> Color {
        switch (agent, a.usesActiveBackground) {
        case (true, true): style.agentSendActiveBackgroundColor
        case (true, false): style.agentSendInactiveBackgroundColor
        case (false, true): style.sendButtonActiveBackgroundColor
        case (false, false): style.sendButtonInactiveBackgroundColor
        }
    }

    private func icon(_ i: SendButtonAppearance.Icon) -> Image {
        switch i {
        case .send: isActive ? style.sendButtonActiveIcon : style.sendButtonInactiveIcon
        case .stop: style.sendButtonStopIcon
        case .agentArrow: style.agentSendIcon
        }
    }

    private func label(_ d: SendButtonAppearance.Description) -> String {
        switch d {
        case .generating: CometChatStrings.composerAIGenerating
        case .send: CometChatStrings.composerSendMessage
        case .disabled: CometChatStrings.composerSendDisabled
        }
    }
}

/// The send disc's surface.
///
/// Ashfaq, 2026-10-05: the send button is glass on iOS 26 too. It is the one composer element
/// treated as a **control** rather than as a surface, so it does not drop its fill the way the
/// box, the toolbar, the previews, the info row, the card and the recorder panel do — a disc
/// with no fill is a bare glyph with no tap target. It takes a glass circle instead, the
/// treatment `CometChatGlassCircle` already gives the Kit's floating controls
/// (`Base/CometChatGlassChrome.swift:94`): `.regular.interactive()` while the button is
/// tappable, so it responds to touch, and plain `.regular` while it is not — the stop state and
/// the inactive state, which take no tap (`SendButtonAppearance.isClickable`).
///
/// Recorded in spec §4.25, and this is the one material the composer carries *inside* the
/// container's, against §4.25's "one material, not two".
///
/// **Tinted since 2026-10-06 (§4.25a; §6.3 row 33 resolved), in both states since ENG-40642.**
/// Untinted, the disc failed on both counts row 33 recorded: a white glyph over clear glass was
/// not reliably legible in light mode over a pale conversation, and the active and inactive
/// discs — which v5 separates by fill alone — became the same circle. `fill` is the disc's own
/// v5 fill for its state, so the glyph gets its contrast back, the two states differ as they do
/// in v5, and the disc stays real glass: it still refracts and still takes a specular highlight.
/// Master plan §4 permits precisely this and no more — "glass can be tinted, not restyled" — and
/// no metric, shape or motion moved.
///
/// The gate is the one gate, reached the same way `CometChatGlassCircle` reaches it, and on
/// `.fallback`, under Reduce Transparency and on every iOS 18–25 device this is v5's filled
/// disc, byte for byte.
private struct SendDiscSurface: ViewModifier {
    let style: ResolvedComposerStyle
    /// v5's fill on the opaque path, and the glass's tint on the glass path.
    let fill: Color
    let isInteractive: Bool

    func body(content: Content) -> some View {
        if style.chromeBackgroundIsMaterial, #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(fill).interactive(isInteractive), in: .circle)
        } else {
            content.background(Circle().fill(fill))
        }
    }
}

/// A button style that draws its label as given — no pressed or disabled fading. The send
/// button's states carry their own colours, as Compose's do (SEND:77-122).
struct UndimmedButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}

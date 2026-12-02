import Foundation

/// The Kit's colour table — the one both toolkits read (appearance spec §1, decision A5).
///
/// Data only: no SwiftUI and no UIKit type, so it lives in Core and the SwiftUI theme
/// (`CometChatColorScheme`) and the UIKit theme (`CometChatUIKitTheme`) each turn a value
/// into their own colour type. The values are iOS v5's (`CometChatTheme.swift`, A1), in
/// both modes.
///
/// A token is one of three things, as in v5:
/// - **fixed** — a light / dark pair (the neutrals, the semantic colours, `white`…);
/// - a **reference** to another token (`background1` → `neutral50`), resolved when read, so
///   overriding a neutral moves every token built on it;
/// - a step of the **extended-primary ramp**: the primary mixed toward white or black
///   (§1.2), so the ramp follows any primary.
public enum CometChatPalette {

    // MARK: - Values

    /// An sRGB colour, components 0…1.
    public struct RGBA: Sendable, Hashable, CustomStringConvertible {
        public var red, green, blue, alpha: Double

        public init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
            self.red = red; self.green = green; self.blue = blue; self.alpha = alpha
        }

        /// `0xRRGGBB`.
        public init(hex: UInt32, alpha: Double = 1) {
            self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                      blue: Double(hex & 0xFF) / 255, alpha: alpha)
        }

        public static let white = RGBA(hex: 0xFFFFFF)
        public static let black = RGBA(hex: 0x000000)

        /// v5's mix (`CometChatColorExtensions.swift` `mixWithColor`): `c + (t − c) × p` per
        /// component, then rounded to 8 bits. Alpha is kept.
        public func mixed(toward t: RGBA, amount p: Double) -> RGBA {
            let p = max(0, min(1, p))
            func m(_ c: Double, _ t: Double) -> Double { ((c + (t - c) * p) * 255).rounded() / 255 }
            return RGBA(red: m(red, t.red), green: m(green, t.green), blue: m(blue, t.blue), alpha: alpha)
        }

        public var description: String {
            func c(_ v: Double) -> String { String(format: "%02X", Int((max(0, min(1, v)) * 255).rounded())) }
            return "#" + c(red) + c(green) + c(blue) + (alpha < 0.999 ? c(alpha) : "")
        }
    }

    /// Light or dark.
    public enum Mode: Sendable, CaseIterable {
        case light, dark
    }

    /// A light / dark pair.
    public struct Pair: Sendable, Hashable {
        public let light: RGBA
        public let dark: RGBA
        public init(light: RGBA, dark: RGBA) { self.light = light; self.dark = dark }
        public init(_ both: RGBA) { light = both; dark = both }
        public subscript(_ mode: Mode) -> RGBA { mode == .light ? light : dark }
    }

    /// A step of the §1.2 ramp: the primary mixed toward `toward` by `amount`.
    public struct RampStep: Sendable, Hashable {
        public let toward: RGBA
        public let amount: Double
        public static func white(_ amount: Double) -> RampStep { RampStep(toward: .white, amount: amount) }
        public static func black(_ amount: Double) -> RampStep { RampStep(toward: .black, amount: amount) }
    }

    /// How a token gets its value.
    public enum Definition: Sendable, Hashable {
        case fixed(Pair)
        case reference(Token)
        /// The primary mixed by one step in light mode and another in dark (v5 Theme:46-94).
        case ramp(light: RampStep, dark: RampStep)
    }

    // MARK: - Tokens (§1.1)

    /// The 56 colour tokens — `CometChatColorScheme`'s properties, by name.
    public enum Token: String, Sendable, CaseIterable {
        case primary
        case extendedPrimary50, extendedPrimary100, extendedPrimary200, extendedPrimary300, extendedPrimary400
        case extendedPrimary500, extendedPrimary600, extendedPrimary700, extendedPrimary800, extendedPrimary900
        case neutral50, neutral100, neutral200, neutral300, neutral400
        case neutral500, neutral600, neutral700, neutral800, neutral900
        case info, success, warning, error, messageRead
        case background1, background2, background3, background4
        case strokeDefault, strokeLight, strokeDark, strokeHighlight
        case textPrimary, textSecondary, textTertiary, textDisabled, textWhite, textHighlight
        case iconTintPrimary, iconTintSecondary, iconTintTertiary, iconTintWhite, iconTintHighlight
        case primaryButtonBackground, primaryButtonIconTint, primaryButtonText
        case secondaryButtonBackground, secondaryButtonIconTint, secondaryButtonText
        case linkButton, fabButtonBackground, fabButtonIconTint
        case white, black

        /// The ten `extendedPrimary…` tokens, 50 to 900.
        public static let ramp: [Token] = [
            .extendedPrimary50, .extendedPrimary100, .extendedPrimary200, .extendedPrimary300, .extendedPrimary400,
            .extendedPrimary500, .extendedPrimary600, .extendedPrimary700, .extendedPrimary800, .extendedPrimary900,
        ]
    }

    /// The v5 primary, both modes (Theme:12-13).
    public static let defaultPrimary = RGBA(hex: 0x6852D6)

    /// A token's definition — spec §1.1, v5's `CometChatTheme.swift` line for line.
    public static func definition(of token: Token) -> Definition {
        func fixed(_ light: UInt32, _ dark: UInt32) -> Definition {
            .fixed(Pair(light: RGBA(hex: light), dark: RGBA(hex: dark)))
        }
        switch token {
        case .primary: return fixed(0x6852D6, 0x6852D6)
        // §1.2 — light toward white, dark toward black; 900 the other way (Theme:46-94).
        case .extendedPrimary50: return .ramp(light: .white(0.96), dark: .black(0.80))
        case .extendedPrimary100: return .ramp(light: .white(0.88), dark: .black(0.72))
        case .extendedPrimary200: return .ramp(light: .white(0.77), dark: .black(0.64))
        case .extendedPrimary300: return .ramp(light: .white(0.66), dark: .black(0.56))
        case .extendedPrimary400: return .ramp(light: .white(0.55), dark: .black(0.48))
        case .extendedPrimary500: return .ramp(light: .white(0.44), dark: .black(0.40))
        case .extendedPrimary600: return .ramp(light: .white(0.33), dark: .black(0.32))
        case .extendedPrimary700: return .ramp(light: .white(0.22), dark: .black(0.24))
        case .extendedPrimary800: return .ramp(light: .white(0.11), dark: .black(0.16))
        case .extendedPrimary900: return .ramp(light: .black(0.11), dark: .white(0.08))
        // Neutrals are fixed hex, not derived (Theme:98-137).
        case .neutral50: return fixed(0xFFFFFF, 0x141414)
        case .neutral100: return fixed(0xFAFAFA, 0x1A1A1A)
        case .neutral200: return fixed(0xF5F5F5, 0x272727)
        case .neutral300: return fixed(0xE8E8E8, 0x383838)
        case .neutral400: return fixed(0xDCDCDC, 0x4C4C4C)
        case .neutral500: return fixed(0xA1A1A1, 0x858585)
        case .neutral600: return fixed(0x727272, 0x989898)
        case .neutral700: return fixed(0x5B5B5B, 0xA8A8A8)
        case .neutral800: return fixed(0x434343, 0xC8C8C8)
        case .neutral900: return fixed(0x141414, 0xFFFFFF)
        // Semantic (Theme:352, 378-390).
        case .info: return fixed(0x0B7BEA, 0x0D66BF)
        case .success: return fixed(0x09C26F, 0x0B9F5D)
        case .warning: return fixed(0xFFAB00, 0xD08D04)
        case .error: return fixed(0xF44649, 0xC73C3E)
        case .messageRead: return fixed(0x56E8A7, 0x56E8A7)
        // Surfaces and strokes — references (Theme:141-230).
        case .background1: return .reference(.neutral50)
        case .background2: return .reference(.neutral100)
        case .background3: return .reference(.neutral200)
        case .background4: return .reference(.neutral300)
        case .strokeDefault: return .reference(.neutral300)
        case .strokeLight: return .reference(.neutral200)
        case .strokeDark: return .reference(.neutral400)
        case .strokeHighlight: return .reference(.primary)
        // Content (Theme:232-350).
        case .textPrimary: return .reference(.neutral900)
        case .textSecondary: return .reference(.neutral600)
        case .textTertiary: return .reference(.neutral500)
        case .textDisabled: return .reference(.neutral400)
        case .textWhite: return .reference(.neutral50)
        case .textHighlight: return .reference(.primary)
        case .iconTintPrimary: return .reference(.neutral900)
        case .iconTintSecondary: return .reference(.neutral500)
        case .iconTintTertiary: return .reference(.neutral400)
        case .iconTintWhite: return .reference(.neutral50)
        case .iconTintHighlight: return .reference(.primary)
        // Controls (Theme:416-476). v5 has no link-button colour: Android's `infoColor`.
        case .primaryButtonBackground: return .reference(.primary)
        case .primaryButtonIconTint: return fixed(0xFFFFFF, 0xFFFFFF)
        case .primaryButtonText: return fixed(0xFFFFFF, 0xFFFFFF)
        case .secondaryButtonBackground: return .reference(.neutral800)
        case .secondaryButtonIconTint: return .reference(.neutral800)
        case .secondaryButtonText: return .reference(.neutral800)
        case .linkButton: return .reference(.info)
        case .fabButtonBackground: return .reference(.primary)
        case .fabButtonIconTint: return fixed(0xFFFFFF, 0xFFFFFF)
        case .white: return fixed(0xFFFFFF, 0xFFFFFF)
        case .black: return fixed(0x141414, 0x141414)
        }
    }

    /// A token's value in `mode`, references followed and the ramp mixed from `primary`
    /// (the table's own primary when nil).
    public static func color(_ token: Token, _ mode: Mode, primary: RGBA? = nil) -> RGBA {
        switch definition(of: token) {
        case .fixed(let pair):
            if token == .primary, let primary { return primary }
            return pair[mode]
        case .reference(let other):
            return color(other, mode, primary: primary)
        case .ramp(let light, let dark):
            let step = mode == .light ? light : dark
            return (primary ?? color(.primary, mode)).mixed(toward: step.toward, amount: step.amount)
        }
    }

    /// The §1.2 ramp for `primary` in `mode` — what `CometChatColorScheme.derived(primary:isDark:)`
    /// and UIKit's `setBrandColor(_:)` compute.
    public static func ramp(primary: RGBA, _ mode: Mode) -> [Token: RGBA] {
        Dictionary(uniqueKeysWithValues: Token.ramp.map { ($0, color($0, mode, primary: primary)) })
    }

    // MARK: - Fixed values (§1.3)

    /// v5 literals that are not tokens: both toolkits read one number, but they are not themeable.
    public enum Constant: String, Sendable, CaseIterable {
        /// The composer's code-block box (CMCS:36-66).
        case composerCodeBlockBackground, composerCodeBlockBorder
        /// A link in the composer's draft — v5's `UIColor.systemBlue`, resolved (CCMC:2868-2869).
        case composerDraftLink
        /// The attachment tile's overlays (TILE:62-95, 217-235, 411-416).
        case overlayMediaDim, overlayChipDim, overlayVideoBadge, overlayDurationChip
        /// The info row's divider — `neutral900` (LFV:30-36).
        case infoDivider
        /// The create-poll options' dividers — v5's inset-grouped table separator, the system's
        /// `UIColor.separator` resolved (`CometChatCreatePoll.swift:34-40` sets no colour).
        case pollOptionDivider
        /// An outgoing bubble's quoted message — v5's `white.withAlphaComponent(0.2)`
        /// (`MessageBubbleStyle.swift:139-157`).
        case messageQuoteOutgoingBackground
        /// The text bubble's code background on the outgoing palette — white 10 %
        /// (`MessagesDataSource.swift:1097-1107`).
        case bubbleOutgoingCodeBackground
        /// The text bubble's block-quote background on the outgoing palette — white 20 %
        /// (`CometChatTextBubble.swift:447-450`).
        case bubbleOutgoingQuoteBackground
        /// A code block's language label, which v5 does not draw: Android's white 60 % on the
        /// outgoing palette and #888888 on the incoming (`CometChatTextBubble.kt:818-822`).
        case bubbleCodeLanguageOutgoing, bubbleCodeLanguageIncoming
        /// The media grid's "+N" scrim — black 45 % (`GalleryBubbleStyle.swift:82`).
        case bubbleMediaOverflowScrim
        /// A video tile's play badge — black 50 % (`CometChatMultiAttachmentBubbles.swift:322`).
        case bubbleMediaPlayBadge
        /// A video tile's duration pill — black 60 % (`CometChatMultiAttachmentBubbles.swift:352`).
        case bubbleMediaDurationPill
        /// The legacy video bubble's play button — #141414 60 % (`VideoBubbleStyle.swift`
        /// `playButtonBackgroundColor`, applied in `CometChatVideoBubble.swift:137`).
        case bubbleLegacyVideoPlayButton
        /// An outgoing file bubble's cards and toggle — white 15 %
        /// (`CometChatMultiAttachmentBubbles.swift:652-654`, `:781-783`).
        case bubbleFileCardOutgoing
        /// An outgoing file card's size line — white 70 % (`CometChatMultiAttachmentBubbles.swift:802-804`).
        case bubbleFileMetaOutgoing
        /// The moderation warning under a disapproved message — v5's `errorColor100`
        /// (`ModerationStyle.swift:12`, `CometChatTheme.swift:394-397`), which has no v6 token.
        case moderationBackground
        /// An outgoing audio bubble's cards and toggle — white 18 % (`CometChatMultiAttachmentBubbles.swift:1379-1380`).
        case bubbleAudioCardOutgoing
        /// An outgoing audio card's time line — white 70 % (`CometChatMultiAttachmentBubbles.swift:1389-1390`).
        case bubbleAudioTimeOutgoing
        /// An outgoing audio card's unplayed seek track — white 40 % (`CometChatMultiAttachmentBubbles.swift:1394-1395`).
        case bubbleAudioTrackOutgoing
        /// The audio card's seek knob edge — black 12 % (`CometChatMultiAttachmentBubbles.swift:1363`).
        case bubbleAudioKnobStroke
        /// An outgoing voice note's unplayed waveform bars — white 50 %. v5's waveform is a
        /// one-colour GIF, so the split is Compose's (`CometChatAudioBubbleStyle.kt:180`).
        case bubbleVoiceNoteUnplayedOutgoing
        /// The option menu's row dividers — v5's plain table separator, the system's
        /// `UIColor.separator` resolved (`MessagePopupViewController.swift:35` sets no colour).
        case messageOptionDivider
        /// A sticker's time pill over its transparent container — black 60 %
        /// (`StickerBubbleStyle.swift:38`, `MessageUtils.swift:84`).
        case bubbleStickerTimePill
        /// The meeting bubble's separator on the outgoing palette — v5's
        /// `white.withAlphaComponent(0.3)` (`CallBubbleStyle.swift:79`).
        case bubbleMeetingSeparatorOutgoing
        /// The message list's pagination spinner — v5's `ActivityIndicator` in the v4 palette's
        /// `accent600`, `accent` (#141414 / #FFFFFF) at 58 % (`ActivityIndicator.swift:27`,
        /// `Palette.swift:27`).
        case messageListSpinner
        /// The smart-replies and summary panels' shadow — v5's `applyCornerRadiusAndShadow`
        /// default, black 10 % (`UIView+Extensions.swift:406-421`; `CometChatAISmartReply.swift:118`,
        /// `CometChatAIConversationSummary.swift:112`).
        case messageListAIPanelShadow
        /// The collaborative bubble's divider above Open — v5's hardcoded `.black.withAlphaComponent(0.4)`
        /// on both sides; its style's `dividerTint` is never read (`CometChatCollaborativeBubble.swift:53`).
        case bubbleCollaborativeSeparator
        /// The media viewer's hairline under the bar — v5's `white.withAlphaComponent(0.15)`
        /// (`CometChatMediaViewer.swift:125`).
        case mediaViewerSeparator
        /// The media viewer's no-preview circle — white 12 % (`CometChatMediaViewer.swift:415`).
        case mediaViewerNoPreviewCircle
        /// The media viewer's no-preview subtitle — white 70 % (`CometChatMediaViewer.swift:432`).
        case mediaViewerNoPreviewSubtitle
        /// The video viewer's unplayed seek track — white 35 % (`CometChatMediaViewer.swift:701`).
        case mediaViewerSeekTrack
        /// The AI assistant bubble's code-block syntax colours — v5's `UIColor.systemBlue`,
        /// `.systemOrange` and `.systemGreen`, resolved as `composerDraftLink` resolves systemBlue
        /// (`MarkdownParserBubble.swift:314-319`). No v6 token matches, and Android has none to take:
        /// it highlights nothing (android-bugs.md §3 L261, the deviation).
        case bubbleCodeSyntaxKeyword, bubbleCodeSyntaxString, bubbleCodeSyntaxComment
    }

    public static func definition(of constant: Constant) -> Definition {
        switch constant {
        case .composerCodeBlockBackground: .fixed(Pair(light: RGBA(hex: 0xF5F5F5), dark: RGBA(hex: 0x2C2C2E)))
        case .composerCodeBlockBorder: .fixed(Pair(light: RGBA(hex: 0xE8E8E8), dark: RGBA(hex: 0x3A3A3C)))
        case .composerDraftLink: .fixed(Pair(light: RGBA(hex: 0x007AFF), dark: RGBA(hex: 0x0A84FF)))
        case .overlayMediaDim, .overlayVideoBadge: .fixed(Pair(RGBA(hex: 0x000000, alpha: 0.45)))
        case .overlayChipDim, .overlayDurationChip: .fixed(Pair(RGBA(hex: 0x000000, alpha: 0.55)))
        case .infoDivider: .reference(.neutral900)
        case .pollOptionDivider: .fixed(Pair(light: RGBA(hex: 0x3C3C43, alpha: 0.29),
                                             dark: RGBA(hex: 0x545458, alpha: 0.6)))
        case .messageQuoteOutgoingBackground: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.2)))
        case .bubbleOutgoingCodeBackground: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.1)))
        case .bubbleOutgoingQuoteBackground: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.2)))
        case .bubbleCodeLanguageOutgoing: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.6)))
        case .bubbleCodeLanguageIncoming: .fixed(Pair(RGBA(hex: 0x888888)))
        case .bubbleMediaOverflowScrim: .fixed(Pair(RGBA(hex: 0x000000, alpha: 0.45)))
        case .bubbleMediaPlayBadge: .fixed(Pair(RGBA(hex: 0x000000, alpha: 0.5)))
        case .bubbleMediaDurationPill: .fixed(Pair(RGBA(hex: 0x000000, alpha: 0.6)))
        case .bubbleLegacyVideoPlayButton: .fixed(Pair(RGBA(hex: 0x141414, alpha: 0.6)))
        case .bubbleFileCardOutgoing: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.15)))
        case .bubbleFileMetaOutgoing: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.7)))
        case .moderationBackground: .fixed(Pair(light: RGBA(hex: 0xF9EAEF), dark: RGBA(hex: 0x3A0C05)))
        case .bubbleAudioCardOutgoing: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.18)))
        case .bubbleAudioTimeOutgoing: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.7)))
        case .bubbleAudioTrackOutgoing: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.4)))
        case .bubbleAudioKnobStroke: .fixed(Pair(RGBA(hex: 0x000000, alpha: 0.12)))
        case .bubbleVoiceNoteUnplayedOutgoing: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.5)))
        case .messageOptionDivider: .fixed(Pair(light: RGBA(hex: 0x3C3C43, alpha: 0.29),
                                                dark: RGBA(hex: 0x545458, alpha: 0.6)))
        case .bubbleStickerTimePill: .fixed(Pair(RGBA(hex: 0x000000, alpha: 0.6)))
        case .bubbleMeetingSeparatorOutgoing: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.3)))
        case .messageListSpinner: .fixed(Pair(light: RGBA(hex: 0x141414, alpha: 0.58),
                                              dark: RGBA(hex: 0xFFFFFF, alpha: 0.58)))
        case .messageListAIPanelShadow: .fixed(Pair(RGBA(hex: 0x000000, alpha: 0.1)))
        case .bubbleCollaborativeSeparator: .fixed(Pair(RGBA(hex: 0x000000, alpha: 0.4)))
        case .mediaViewerSeparator: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.15)))
        case .mediaViewerNoPreviewCircle: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.12)))
        case .mediaViewerNoPreviewSubtitle: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.7)))
        case .mediaViewerSeekTrack: .fixed(Pair(RGBA(hex: 0xFFFFFF, alpha: 0.35)))
        case .bubbleCodeSyntaxKeyword: .fixed(Pair(light: RGBA(hex: 0x007AFF), dark: RGBA(hex: 0x0A84FF)))
        case .bubbleCodeSyntaxString: .fixed(Pair(light: RGBA(hex: 0xFF9500), dark: RGBA(hex: 0xFF9F0A)))
        case .bubbleCodeSyntaxComment: .fixed(Pair(light: RGBA(hex: 0x34C759), dark: RGBA(hex: 0x30D158)))
        }
    }

    public static func color(_ constant: Constant, _ mode: Mode) -> RGBA {
        switch definition(of: constant) {
        case .fixed(let pair): pair[mode]
        case .reference(let token): color(token, mode)
        case .ramp: fatalError("no constant is a ramp step")
        }
    }
}

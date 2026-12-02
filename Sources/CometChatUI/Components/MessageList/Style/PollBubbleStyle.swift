import SwiftUI
import CometChatCore

// The poll bubble's content style (bubbles.md §4.11, B4): sparse, every property Optional, nested
// on `MessageBubbleStyle` so the list's incoming and outgoing styles each carry one — Compose's
// `CometChatMessageBubbleStyle.pollBubbleStyle` (`CometChatMessageBubbleStyle.kt:107`) over its
// `CometChatPollBubbleStyle` (`style/CometChatPollBubbleStyle.kt:67-100`). Unset values are v5's
// (`PollBubbleStyle.swift:55-131`, `PollsOptionView.swift:97-196`), never Compose's defaults.
//
// Compose's fields, and where each landed: `titleText*` → `question*`, `optionText*` → `option*`,
// `selectedIconTint` → `selectedTint`, `unselectedRadioButtonStrokeColor` → `unselectedTint`,
// `unselectedRadioButtonStrokeWidth` → `unselectedStrokeWidth`, `progressColor`,
// `progressBackgroundColor` → `progressTrack`, `progressIndeterminateTint` → `spinnerTint`,
// `voteCountText*` → `count*`, `optionAvatarStyle` → `avatarStyle`. Five are declared and never
// read by Compose, so they are declared here and draw nothing (L23: `selectedRadioButton*`;
// L168: `unselectedRadioButtonCornerRadius`, `unselectedIconTint`).

public struct PollBubbleStyle: Equatable, Sendable {
    /// The question. Default v5's `neutral900`, `white` outgoing (`PollBubbleStyle.swift:114`, `:123`).
    public var questionColor: Color?
    /// Default v5's Heading4 bold (`PollBubbleStyle.swift:55`).
    public var questionFont: Font?
    /// Each option's text. Default v5's `neutral900`, `white` outgoing (`:117`, `:126`).
    public var optionColor: Color?
    /// Default v5's Body regular (`:71`).
    public var optionFont: Font?
    /// The check on my option. Default v5's `primary`, `white` outgoing (`:116`, `:125`).
    public var selectedTint: Color?
    /// The empty circle on every other option. Default v5's `neutral500`, `white` outgoing (`:115`, `:124`).
    public var unselectedTint: Color?
    /// Set, the empty indicator is drawn as Compose draws it — a ring of this width
    /// (`CometChatPollBubble.kt:553-561`); unset, v5's `circle` symbol (`CometChatPollsBubble.swift:49`).
    public var unselectedStrokeWidth: CGFloat?
    /// The bar's fill. Default v5's `primary`, `white` outgoing (`:119`, `:128`).
    public var progressColor: Color?
    /// The bar's track. Default v5's `neutral400`, both sides (`:118`, `:127`).
    public var progressTrack: Color?
    /// The spinner while a vote is in flight — Compose's `progressIndeterminateTint`. Default v5's
    /// spinner colour, the bar's fill (`PollsOptionView.swift:189`).
    public var spinnerTint: Color?
    /// The vote count beside the avatars. Default v5's `neutral900`, `white` outgoing (`:120`, `:129`).
    public var countColor: Color?
    /// Default v5's Body regular (`:93`).
    public var countFont: Font?
    /// The voters' avatars. Default v5's: 20 pt, Caption2 regular initials (`PollsOptionView.swift:97-101`),
    /// `white` on `extendedPrimary500` (`AvatarStyle.swift:13-26`).
    public var avatarStyle: AvatarStyle?
    /// Inert, as Compose's — declared, never read (`style/CometChatPollBubbleStyle.kt:73-75`; L23).
    public var selectedRadioButtonStrokeColor: Color?
    /// Inert, as Compose's (L23).
    public var selectedRadioButtonStrokeWidth: CGFloat?
    /// Inert, as Compose's (L23).
    public var selectedRadioButtonCornerRadius: CGFloat?
    /// Inert, as Compose's: the empty indicator is always a circle (`CometChatPollBubble.kt:556`; L168).
    public var unselectedRadioButtonCornerRadius: CGFloat?
    /// Inert, as Compose's: never read (`style/CometChatPollBubbleStyle.kt:80`; L168).
    public var unselectedIconTint: Color?

    public init(questionColor: Color? = nil, questionFont: Font? = nil, optionColor: Color? = nil,
                optionFont: Font? = nil, selectedTint: Color? = nil, unselectedTint: Color? = nil,
                unselectedStrokeWidth: CGFloat? = nil, progressColor: Color? = nil, progressTrack: Color? = nil,
                spinnerTint: Color? = nil, countColor: Color? = nil, countFont: Font? = nil,
                avatarStyle: AvatarStyle? = nil, selectedRadioButtonStrokeColor: Color? = nil,
                selectedRadioButtonStrokeWidth: CGFloat? = nil, selectedRadioButtonCornerRadius: CGFloat? = nil,
                unselectedRadioButtonCornerRadius: CGFloat? = nil, unselectedIconTint: Color? = nil) {
        self.questionColor = questionColor; self.questionFont = questionFont
        self.optionColor = optionColor; self.optionFont = optionFont
        self.selectedTint = selectedTint; self.unselectedTint = unselectedTint
        self.unselectedStrokeWidth = unselectedStrokeWidth
        self.progressColor = progressColor; self.progressTrack = progressTrack; self.spinnerTint = spinnerTint
        self.countColor = countColor; self.countFont = countFont; self.avatarStyle = avatarStyle
        self.selectedRadioButtonStrokeColor = selectedRadioButtonStrokeColor
        self.selectedRadioButtonStrokeWidth = selectedRadioButtonStrokeWidth
        self.selectedRadioButtonCornerRadius = selectedRadioButtonCornerRadius
        self.unselectedRadioButtonCornerRadius = unselectedRadioButtonCornerRadius
        self.unselectedIconTint = unselectedIconTint
    }

    /// `self`'s values over `base`'s, field by field.
    public func merged(over base: PollBubbleStyle?) -> PollBubbleStyle {
        guard let base else { return self }
        return PollBubbleStyle(
            questionColor: questionColor ?? base.questionColor, questionFont: questionFont ?? base.questionFont,
            optionColor: optionColor ?? base.optionColor, optionFont: optionFont ?? base.optionFont,
            selectedTint: selectedTint ?? base.selectedTint, unselectedTint: unselectedTint ?? base.unselectedTint,
            unselectedStrokeWidth: unselectedStrokeWidth ?? base.unselectedStrokeWidth,
            progressColor: progressColor ?? base.progressColor, progressTrack: progressTrack ?? base.progressTrack,
            spinnerTint: spinnerTint ?? base.spinnerTint,
            countColor: countColor ?? base.countColor, countFont: countFont ?? base.countFont,
            avatarStyle: avatarStyle ?? base.avatarStyle,
            selectedRadioButtonStrokeColor: selectedRadioButtonStrokeColor ?? base.selectedRadioButtonStrokeColor,
            selectedRadioButtonStrokeWidth: selectedRadioButtonStrokeWidth ?? base.selectedRadioButtonStrokeWidth,
            selectedRadioButtonCornerRadius: selectedRadioButtonCornerRadius ?? base.selectedRadioButtonCornerRadius,
            unselectedRadioButtonCornerRadius: unselectedRadioButtonCornerRadius ?? base.unselectedRadioButtonCornerRadius,
            unselectedIconTint: unselectedIconTint ?? base.unselectedIconTint)
    }
}

/// The poll bubble's style with every drawn value decided. The inert fields are not carried.
struct ResolvedPollBubbleStyle {
    let questionColor: Color
    let questionFont: Font
    let optionColor: Color
    let optionFont: Font
    let selectedTint: Color
    let unselectedTint: Color
    let unselectedStrokeWidth: CGFloat?
    let progressColor: Color
    let progressTrack: Color
    let spinnerTint: Color
    let countColor: Color
    let countFont: Font
    let avatarSize: CGFloat
    let avatarBackground: Color
    let avatarTextColor: Color
    let avatarFont: Font

    /// `s` over v5's default for `alignment`. Anything but an outgoing row takes the incoming palette,
    /// as Compose's `else -> incoming()` (`CometChatPollBubble.kt:101-104`).
    init(_ s: PollBubbleStyle, alignment: MessageAlignment, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        let out = alignment == .outgoing
        questionColor = s.questionColor ?? (out ? c.white : c.neutral900)
        questionFont = s.questionFont ?? t.heading4Bold
        optionColor = s.optionColor ?? (out ? c.white : c.neutral900)
        optionFont = s.optionFont ?? t.bodyRegular
        selectedTint = s.selectedTint ?? (out ? c.white : c.primary)
        unselectedTint = s.unselectedTint ?? (out ? c.white : c.neutral500)
        unselectedStrokeWidth = s.unselectedStrokeWidth
        progressColor = s.progressColor ?? (out ? c.white : c.primary)
        progressTrack = s.progressTrack ?? c.neutral400
        spinnerTint = s.spinnerTint ?? progressColor
        countColor = s.countColor ?? (out ? c.white : c.neutral900)
        countFont = s.countFont ?? t.bodyRegular
        let a = s.avatarStyle ?? AvatarStyle()
        avatarSize = a.size ?? 20
        avatarBackground = a.backgroundColor ?? c.avatarFallbackBackground
        avatarTextColor = a.textColor ?? c.avatarFallbackText
        avatarFont = a.font ?? t.caption2Regular
    }
}

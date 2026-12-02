import SwiftUI
import CometChatCore

// The flag-message dialog's appearance (report/CometChatUI.md §3, surface.md §6.1). Sparse
// overrides resolved at render: every property Optional, so a style carries only deliberate
// changes and the theme flows through the rest.
//
// Compose's 42 properties under Compose's names (`CometChatFlagMessageDialogStyle.kt:21-81`),
// less `separatorColor` — there is no 2 dp rule to colour (batch §6.1 A11) — plus v5's scrim.
// Defaults are v5's look (`FlagMessageStyle.swift`, `CometChatFlagMessage.swift` on master-v5).

/// The flag-message dialog's appearance — Compose's `CometChatFlagMessageDialogStyle`.
///
/// On iOS 26 the card is Liquid Glass (batch §6.1 C1): ``backgroundColor`` and ``borderRadius``
/// apply only to the opaque card that iOS 18–25, Reduce Transparency and the `.fallback` path
/// draw. Glass is tintable, not restylable.
public struct CometChatFlagMessageStyle: Equatable, Sendable {

    // The card — CDS :23-31
    /// The card's fill. Default `background1`. **Fallback path only** — ignored when the card is Liquid Glass (batch §6.1 C1).
    public var backgroundColor: Color?
    /// The card's corner radius. Default 18 (v5; Compose 16). **Fallback path only** — the glass card keeps v5's 18.
    public var borderRadius: CGFloat?
    /// The title. Default `textPrimary`.
    public var titleColor: Color?
    /// The title's font. Default `heading2Bold` (v5; Compose `heading3Medium`).
    public var titleTextStyle: Font?
    /// The description. Default `textSecondary`.
    public var subtitleColor: Color?
    /// The description's font. Default `buttonRegular` (v5; Compose `bodyRegular`).
    public var subtitleTextStyle: Font?
    /// The X. Default `iconTintPrimary`.
    public var closeIconColor: Color?
    /// The card's border. Default `strokeDefault`; drawn only when ``strokeWidth`` is above 0.
    public var strokeColor: Color?
    /// The card's border width. Default 0 — v5's card has none (Compose 1).
    public var strokeWidth: CGFloat?

    // The chips — CDS :34-42
    /// A reason chip's corner radius. Default 14 (v5; Compose a capsule).
    public var chipCornerRadius: CGFloat?
    /// A chip's border width. Default 1.
    public var chipStrokeWidth: CGFloat?
    /// A chip's font. Default `bodyRegular`.
    public var chipTextStyle: Font?
    /// The selected chip's fill. Default `extendedPrimary100`.
    public var chipActiveBackgroundColor: Color?
    /// An unselected chip's fill. Default `background1`.
    public var chipInactiveBackgroundColor: Color?
    /// The selected chip's text. Default `textHighlight`.
    public var chipActiveTextColor: Color?
    /// An unselected chip's text. Default `textPrimary`.
    public var chipInactiveTextColor: Color?
    /// The selected chip's border. Default `extendedPrimary200`.
    public var chipActiveBorderColor: Color?
    /// An unselected chip's border. Default `strokeDefault`.
    public var chipInactiveBorderColor: Color?

    // The remark field — CDS :48-54
    /// The "Reason (Optional)" label. Default `textPrimary`.
    public var remarkFieldTitleTextColor: Color?
    /// The label's font. Default `buttonRegular` (v5; Compose `bodyMedium`).
    public var remarkFieldTitleTextStyle: Font?
    /// The remark field's placeholder. Default `textTertiary`.
    public var remarkFieldHintTextColor: Color?
    /// The remark's text. Default `textPrimary`.
    public var remarkFieldTextColor: Color?
    /// The remark's font, and the placeholder's. Default `buttonRegular`.
    public var remarkFieldTextStyle: Font?
    /// The remark field's fill. Default `background2`.
    public var remarkFieldBackgroundColor: Color?
    /// The remark field's border. Default `strokeDefault` (v5; Compose `strokeLight`).
    public var remarkFieldStrokeColor: Color?

    // The buttons — CDS :57-73
    /// Cancel's and Report's corner radius. Default 8.
    public var buttonCornerRadius: CGFloat?
    /// The buttons' border. Default `strokeDark`; drawn only when ``buttonStrokeWidth`` is above 0.
    public var buttonStrokeColor: Color?
    /// The buttons' border width. Default 0 — v5's Cancel is borderless (Compose 1).
    public var buttonStrokeWidth: CGFloat?
    /// Report's fill. Default `primary`.
    public var reportButtonEnabledBackgroundColor: Color?
    /// Report's fill while no reason is selected, drawn at v5's alpha 0.4. Default: the enabled fill (RP-D6).
    public var reportButtonDisabledBackgroundColor: Color?
    /// Report's label. Default `white`.
    public var reportButtonEnabledTextColor: Color?
    /// Report's label while no reason is selected. Default `white`.
    public var reportButtonDisabledTextColor: Color?
    /// Report's font. Default `buttonRegular` (v5; Compose `bodyMedium`).
    public var reportButtonTextStyle: Font?
    /// Cancel's fill. Default clear — v5's Cancel is borderless (Compose `background1`).
    public var cancelButtonEnabledBackgroundColor: Color?
    /// **Inert**, as on both Android toolkits: Cancel is never disabled (android-bugs.md B-3).
    public var cancelButtonDisabledBackgroundColor: Color?
    /// Cancel's label. Default `textPrimary`.
    public var cancelButtonEnabledTextColor: Color?
    /// **Inert**, as on both Android toolkits: Cancel is never disabled (android-bugs.md B-3).
    public var cancelButtonDisabledTextColor: Color?
    /// Cancel's font. Default `buttonRegular` (v5; Compose `bodyMedium`).
    public var cancelButtonTextStyle: Font?

    // Error and progress — CDS :76-80
    /// The error line. Default `error`.
    public var errorTextColor: Color?
    /// The error line's font. Default `buttonRegular` (v5; Compose `caption1Regular`).
    public var errorTextStyle: Font?
    /// The spinner that replaces Report's label while submitting. Default `white` (Compose's — applied, android-bugs.md K-5 not copied).
    public var progressIndicatorColor: Color?

    // v5 only
    /// The dim behind the card — v5's black at 40 %. v5's only; Android's dim is the platform's.
    public var scrimColor: Color?

    /// Creates a style; every `nil` property takes its default.
    public init(
        backgroundColor: Color? = nil,
        borderRadius: CGFloat? = nil,
        titleColor: Color? = nil,
        titleTextStyle: Font? = nil,
        subtitleColor: Color? = nil,
        subtitleTextStyle: Font? = nil,
        closeIconColor: Color? = nil,
        strokeColor: Color? = nil,
        strokeWidth: CGFloat? = nil,
        chipCornerRadius: CGFloat? = nil,
        chipStrokeWidth: CGFloat? = nil,
        chipTextStyle: Font? = nil,
        chipActiveBackgroundColor: Color? = nil,
        chipInactiveBackgroundColor: Color? = nil,
        chipActiveTextColor: Color? = nil,
        chipInactiveTextColor: Color? = nil,
        chipActiveBorderColor: Color? = nil,
        chipInactiveBorderColor: Color? = nil,
        remarkFieldTitleTextColor: Color? = nil,
        remarkFieldTitleTextStyle: Font? = nil,
        remarkFieldHintTextColor: Color? = nil,
        remarkFieldTextColor: Color? = nil,
        remarkFieldTextStyle: Font? = nil,
        remarkFieldBackgroundColor: Color? = nil,
        remarkFieldStrokeColor: Color? = nil,
        buttonCornerRadius: CGFloat? = nil,
        buttonStrokeColor: Color? = nil,
        buttonStrokeWidth: CGFloat? = nil,
        reportButtonEnabledBackgroundColor: Color? = nil,
        reportButtonDisabledBackgroundColor: Color? = nil,
        reportButtonEnabledTextColor: Color? = nil,
        reportButtonDisabledTextColor: Color? = nil,
        reportButtonTextStyle: Font? = nil,
        cancelButtonEnabledBackgroundColor: Color? = nil,
        cancelButtonDisabledBackgroundColor: Color? = nil,
        cancelButtonEnabledTextColor: Color? = nil,
        cancelButtonDisabledTextColor: Color? = nil,
        cancelButtonTextStyle: Font? = nil,
        errorTextColor: Color? = nil,
        errorTextStyle: Font? = nil,
        progressIndicatorColor: Color? = nil,
        scrimColor: Color? = nil
    ) {
        self.backgroundColor = backgroundColor
        self.borderRadius = borderRadius
        self.titleColor = titleColor
        self.titleTextStyle = titleTextStyle
        self.subtitleColor = subtitleColor
        self.subtitleTextStyle = subtitleTextStyle
        self.closeIconColor = closeIconColor
        self.strokeColor = strokeColor
        self.strokeWidth = strokeWidth
        self.chipCornerRadius = chipCornerRadius
        self.chipStrokeWidth = chipStrokeWidth
        self.chipTextStyle = chipTextStyle
        self.chipActiveBackgroundColor = chipActiveBackgroundColor
        self.chipInactiveBackgroundColor = chipInactiveBackgroundColor
        self.chipActiveTextColor = chipActiveTextColor
        self.chipInactiveTextColor = chipInactiveTextColor
        self.chipActiveBorderColor = chipActiveBorderColor
        self.chipInactiveBorderColor = chipInactiveBorderColor
        self.remarkFieldTitleTextColor = remarkFieldTitleTextColor
        self.remarkFieldTitleTextStyle = remarkFieldTitleTextStyle
        self.remarkFieldHintTextColor = remarkFieldHintTextColor
        self.remarkFieldTextColor = remarkFieldTextColor
        self.remarkFieldTextStyle = remarkFieldTextStyle
        self.remarkFieldBackgroundColor = remarkFieldBackgroundColor
        self.remarkFieldStrokeColor = remarkFieldStrokeColor
        self.buttonCornerRadius = buttonCornerRadius
        self.buttonStrokeColor = buttonStrokeColor
        self.buttonStrokeWidth = buttonStrokeWidth
        self.reportButtonEnabledBackgroundColor = reportButtonEnabledBackgroundColor
        self.reportButtonDisabledBackgroundColor = reportButtonDisabledBackgroundColor
        self.reportButtonEnabledTextColor = reportButtonEnabledTextColor
        self.reportButtonDisabledTextColor = reportButtonDisabledTextColor
        self.reportButtonTextStyle = reportButtonTextStyle
        self.cancelButtonEnabledBackgroundColor = cancelButtonEnabledBackgroundColor
        self.cancelButtonDisabledBackgroundColor = cancelButtonDisabledBackgroundColor
        self.cancelButtonEnabledTextColor = cancelButtonEnabledTextColor
        self.cancelButtonDisabledTextColor = cancelButtonDisabledTextColor
        self.cancelButtonTextStyle = cancelButtonTextStyle
        self.errorTextColor = errorTextColor
        self.errorTextStyle = errorTextStyle
        self.progressIndicatorColor = progressIndicatorColor
        self.scrimColor = scrimColor
    }
}

// MARK: - Resolution

/// ``CometChatFlagMessageStyle`` with the theme applied — computed once per `body`, the
/// pattern of `ResolvedStickerKeyboardStyle`. The two Cancel-disabled colours are not resolved:
/// nothing reads them (B-3).
struct ResolvedFlagMessageStyle {
    let backgroundColor: Color
    let borderRadius: CGFloat
    let titleColor: Color
    let titleTextStyle: Font
    let subtitleColor: Color
    let subtitleTextStyle: Font
    let closeIconColor: Color
    let strokeColor: Color
    let strokeWidth: CGFloat
    let chipCornerRadius: CGFloat
    let chipStrokeWidth: CGFloat
    let chipTextStyle: Font
    let chipActiveBackgroundColor: Color
    let chipInactiveBackgroundColor: Color
    let chipActiveTextColor: Color
    let chipInactiveTextColor: Color
    let chipActiveBorderColor: Color
    let chipInactiveBorderColor: Color
    let remarkFieldTitleTextColor: Color
    let remarkFieldTitleTextStyle: Font
    let remarkFieldHintTextColor: Color
    let remarkFieldTextColor: Color
    let remarkFieldTextStyle: Font
    let remarkFieldBackgroundColor: Color
    let remarkFieldStrokeColor: Color
    let buttonCornerRadius: CGFloat
    let buttonStrokeColor: Color
    let buttonStrokeWidth: CGFloat
    let reportButtonEnabledBackgroundColor: Color
    let reportButtonDisabledBackgroundColor: Color
    let reportButtonEnabledTextColor: Color
    let reportButtonDisabledTextColor: Color
    let reportButtonTextStyle: Font
    let cancelButtonEnabledBackgroundColor: Color
    let cancelButtonEnabledTextColor: Color
    let cancelButtonTextStyle: Font
    let errorTextColor: Color
    let errorTextStyle: Font
    let progressIndicatorColor: Color
    let scrimColor: Color
    /// Whether the card is Liquid Glass — Core's one rule, `GlassRendering.isMaterial`, over the
    /// environment's render path and Reduce Transparency (batch §6.1 C1). Read by the card's
    /// surface and by nothing else.
    let cardIsMaterial: Bool

    /// Resolves `s` against `theme`'s colours for `colorScheme`: each `nil` property takes v5's
    /// default.
    init(_ s: CometChatFlagMessageStyle, theme: CometChatTheme, colorScheme: ColorScheme,
         renderPath: RenderPath = .fallback, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme)
        let t = theme.typography
        typealias M = FlagMessageMetrics
        backgroundColor = s.backgroundColor ?? c.background1
        borderRadius = s.borderRadius ?? M.cardCornerRadius
        titleColor = s.titleColor ?? c.textPrimary
        titleTextStyle = s.titleTextStyle ?? t.heading2Bold
        subtitleColor = s.subtitleColor ?? c.textSecondary
        subtitleTextStyle = s.subtitleTextStyle ?? t.buttonRegular
        closeIconColor = s.closeIconColor ?? c.iconTintPrimary
        strokeColor = s.strokeColor ?? c.strokeDefault
        strokeWidth = s.strokeWidth ?? 0
        chipCornerRadius = s.chipCornerRadius ?? M.chipCornerRadius
        chipStrokeWidth = s.chipStrokeWidth ?? M.chipBorderWidth
        chipTextStyle = s.chipTextStyle ?? t.bodyRegular
        chipActiveBackgroundColor = s.chipActiveBackgroundColor ?? c.extendedPrimary100
        chipInactiveBackgroundColor = s.chipInactiveBackgroundColor ?? c.background1
        chipActiveTextColor = s.chipActiveTextColor ?? c.textHighlight
        chipInactiveTextColor = s.chipInactiveTextColor ?? c.textPrimary
        chipActiveBorderColor = s.chipActiveBorderColor ?? c.extendedPrimary200
        chipInactiveBorderColor = s.chipInactiveBorderColor ?? c.strokeDefault
        remarkFieldTitleTextColor = s.remarkFieldTitleTextColor ?? c.textPrimary
        remarkFieldTitleTextStyle = s.remarkFieldTitleTextStyle ?? t.buttonRegular
        remarkFieldHintTextColor = s.remarkFieldHintTextColor ?? c.textTertiary
        remarkFieldTextColor = s.remarkFieldTextColor ?? c.textPrimary
        remarkFieldTextStyle = s.remarkFieldTextStyle ?? t.buttonRegular
        remarkFieldBackgroundColor = s.remarkFieldBackgroundColor ?? c.background2
        remarkFieldStrokeColor = s.remarkFieldStrokeColor ?? c.strokeDefault
        buttonCornerRadius = s.buttonCornerRadius ?? M.buttonCornerRadius
        buttonStrokeColor = s.buttonStrokeColor ?? c.strokeDark
        buttonStrokeWidth = s.buttonStrokeWidth ?? 0
        let reportFill = s.reportButtonEnabledBackgroundColor ?? c.primary
        reportButtonEnabledBackgroundColor = reportFill
        reportButtonDisabledBackgroundColor = s.reportButtonDisabledBackgroundColor ?? reportFill
        reportButtonEnabledTextColor = s.reportButtonEnabledTextColor ?? c.white
        reportButtonDisabledTextColor = s.reportButtonDisabledTextColor ?? c.white
        reportButtonTextStyle = s.reportButtonTextStyle ?? t.buttonRegular
        cancelButtonEnabledBackgroundColor = s.cancelButtonEnabledBackgroundColor ?? .clear
        cancelButtonEnabledTextColor = s.cancelButtonEnabledTextColor ?? c.textPrimary
        cancelButtonTextStyle = s.cancelButtonTextStyle ?? t.buttonRegular
        errorTextColor = s.errorTextColor ?? c.error
        errorTextStyle = s.errorTextStyle ?? t.buttonRegular
        progressIndicatorColor = s.progressIndicatorColor ?? c.white
        scrimColor = s.scrimColor ?? c.black.opacity(M.scrimOpacity)
        cardIsMaterial = GlassRendering.isMaterial(renderPath: renderPath,
                                                   reduceTransparency: reduceTransparency)
    }
}

// MARK: - Metrics

/// v5's dialog geometry (`CometChatFlagMessage.swift`, `FlagMessageCell.swift` on master-v5),
/// named. The theme has no spacing tokens, so these are literals.
enum FlagMessageMetrics {
    /// The card's corner radius — and the glass card's, whatever the style says (V5 `:120`).
    static let cardCornerRadius: CGFloat = 18
    /// The card's leading and trailing inset from the screen (V5 `:125-126`).
    static let cardSideInset: CGFloat = 20
    /// The card is at most this share of the screen's height (V5 `:130-131`).
    static let cardMaxHeightFraction: CGFloat = 0.9
    /// The main stack's spacing, and its top / leading / trailing inset — `p4` (V5 `:137-147`).
    static let stackSpacing: CGFloat = 16
    /// The main stack's bottom inset — `p5` (V5 `:148`).
    static let stackBottomInset: CGFloat = 20
    /// Between the title line and the description — `p2` (V5 `:162`).
    static let headerSpacing: CGFloat = 8
    /// The X's side (Android LAY `:36-42`).
    static let closeIconSize: CGFloat = 24
    /// A chip's height (V5 `:426`).
    static let chipHeight: CGFloat = 34
    /// A chip is its text plus this wide (V5 `:425`).
    static let chipExtraWidth: CGFloat = 28
    /// A chip's corner radius (V5C `:32`).
    static let chipCornerRadius: CGFloat = 14
    /// A chip's border width (V5C `:33`).
    static let chipBorderWidth: CGFloat = 1
    /// Between two chips — the layout's line spacing (V5 `:213`).
    static let chipSpacing: CGFloat = 8
    /// The chip list stops growing here and scrolls (V5 `:297`).
    static let reasonsMaxHeight: CGFloat = 210
    /// Below the cap the list is its content plus this (V5 `:303`).
    static let reasonsExtraHeight: CGFloat = 10
    /// Between the remark label and the field (V5 `:257`).
    static let remarkSpacing: CGFloat = 6
    /// The remark field's height (V5 `:241`).
    static let remarkHeight: CGFloat = 90
    /// The remark field's corner radius (V5 `:184`).
    static let remarkCornerRadius: CGFloat = 8
    /// The remark text's inset — v5's `textContainerInset` 10 / 8 (V5 `:190`).
    static let remarkInsetVertical: CGFloat = 10
    static let remarkInsetHorizontal: CGFloat = 8
    /// The placeholder's offset from the field's corner (V5 `:246-247`).
    static let placeholderInset: CGFloat = 8
    /// The buttons' height (V5 `:273`).
    static let buttonHeight: CGFloat = 44
    /// Between Cancel and Report (V5 `:271`).
    static let buttonSpacing: CGFloat = 12
    /// The buttons' corner radius (V5 `:198`).
    static let buttonCornerRadius: CGFloat = 8
    /// Report's alpha while no reason is selected (V5 `:312`).
    static let disabledAlpha: Double = 0.4
    /// The scrim's opacity (V5 `:86`).
    static let scrimOpacity: Double = 0.4
}

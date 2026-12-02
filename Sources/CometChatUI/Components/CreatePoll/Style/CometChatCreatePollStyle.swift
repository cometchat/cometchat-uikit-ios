import SwiftUI
import CometChatCore

// Compose's `CometChatCreatePollStyle` — all 37 properties, Compose's names
// (`chatuikit-compose/…/createpoll/style/CometChatCreatePollStyle.kt:55-212` at
// ff3d94b42), each Optional and resolved at render so a style carries only
// deliberate changes (plan §6.3).
//
// Defaults are v5's (`Extensions/Polls/CreatePollStyle.swift` at origin/master-v5)
// wherever v5's style has the property, because the form looks exactly like v5's
// (createpoll.md §5, §5.1). Where the element is v5's navigation-bar control rather
// than Android's, the property styles that control:
//
//   backIconTint           → Cancel's title colour (v5 `cancelButtonTextColor`)
//   submitButton…          → the navigation bar's Send: its title colour and font,
//                            and its background, corner and stroke — clear, as v5's
//   separatorColor         → the hairline under the navigation bar and between rows
//                            (unset, the rows' dividers are v5's system separator)
//   progressIndicatorColor → the spinner in v5's "Creating Poll…" alert
//
// `cornerRadius`, `strokeWidth` and `strokeColor` round and stroke the form, as v5's
// `setupStyle` does to its view (V5P:189-192). Compose declares them and never reads
// them (CPS:59-61; android-bugs #40) — wired by the appearance pass (spec §5).

/// The create-poll form's appearance — Compose's `CometChatCreatePollStyle`, all
/// 37 properties under Compose's names.
///
/// Every property is optional; a `nil` one takes v5's default from the theme. The
/// `submitButton…` properties style the navigation bar's Send and ``backIconTint``
/// styles Cancel's title. ``cornerRadius``, ``strokeWidth`` and ``strokeColor``
/// round and stroke the whole form, as v5's do.
public struct CometChatCreatePollStyle: Equatable, Sendable {
    // Container
    /// The form's background, and the navigation bar's when it is not Liquid Glass. Default `background1`.
    public var backgroundColor: Color?
    /// The form's corner radius. Default `nil`: square, nothing clipped.
    public var cornerRadius: CGFloat?
    /// The form's border width. Default 0.
    public var strokeWidth: CGFloat?
    /// The form's border colour. Default `strokeLight`.
    public var strokeColor: Color?

    // Title
    /// The navigation bar title's colour. Default `textPrimary`.
    public var titleTextColor: Color?
    /// The navigation bar title's font. Default `.headline`, the system's inline title.
    public var titleTextStyle: Font?

    // Question section
    /// The QUESTION header's colour. Default `textPrimary`.
    public var questionTitleTextColor: Color?
    /// The QUESTION header's font. Default `heading4Regular`.
    public var questionTitleTextStyle: Font?
    /// The question's text colour. Default `textPrimary`.
    public var questionTextColor: Color?
    /// The question's font, placeholder included. Default `bodyMedium`.
    public var questionTextStyle: Font?
    /// The question's placeholder colour. Default `textTertiary`.
    public var questionHintColor: Color?
    /// The question box's fill. Default `background3`.
    public var questionBackgroundColor: Color?
    /// The question box's corner radius. Default 8.
    public var questionCornerRadius: CGFloat?
    /// The question box's border width. Default 0.
    public var questionStrokeWidth: CGFloat?
    /// The question box's border colour. Default `strokeDefault`.
    public var questionStrokeColor: Color?

    // Options section
    /// The OPTIONS header's colour. Default `textPrimary`.
    public var optionTitleTextColor: Color?
    /// The OPTIONS header's font. Default `heading4Regular`.
    public var optionTitleTextStyle: Font?
    /// An option's text colour. Default `textPrimary`.
    public var optionTextColor: Color?
    /// An option's font, placeholder included. Default `bodyMedium`.
    public var optionTextStyle: Font?
    /// An option's placeholder colour. Default `textTertiary`.
    public var optionHintColor: Color?
    /// An option row's fill. Default `background3`.
    public var optionBackgroundColor: Color?
    /// An option row's corner radius. Default 8.
    public var optionCornerRadius: CGFloat?
    /// An option row's border width. Default 0.
    public var optionStrokeWidth: CGFloat?
    /// An option row's border colour. Default `strokeDefault`.
    public var optionStrokeColor: Color?

    // Icons
    /// The drag handle on a filled option row. Default `iconTintSecondary`.
    public var dragIconTint: Color?
    /// Cancel's title colour — v5's dismiss control is the text button Cancel.
    /// Default `textSecondary`.
    public var backIconTint: Color?

    // Separator
    /// The hairline under the navigation bar and between option rows. Default `strokeLight`
    /// under the bar; between the rows v5's table separator, `pollOptionDivider`.
    public var separatorColor: Color?

    // Submit button — v5's navigation-bar Send
    /// Send's fill while enabled. Default clear.
    public var submitButtonBackgroundColor: Color?
    /// Send's fill while disabled. Default clear.
    public var submitButtonDisabledBackgroundColor: Color?
    /// Send's title colour while enabled; disabled, it is `neutral400`. Default `textHighlight`.
    public var submitButtonTextColor: Color?
    /// Send's title font. Default `heading4Medium`.
    public var submitButtonTextStyle: Font?
    /// Send's corner radius. Default 8.
    public var submitButtonCornerRadius: CGFloat?
    /// Send's border width. Default 0.
    public var submitButtonStrokeWidth: CGFloat?
    /// Send's border colour. Default clear.
    public var submitButtonStrokeColor: Color?

    // Progress indicator
    /// The spinner in the "Creating Poll…" alert. Default `iconTintSecondary`.
    public var progressIndicatorColor: Color?

    // Error
    /// The error banner's text colour. Default `error`.
    public var errorTextColor: Color?
    /// The error banner's font. Default `bodyRegular`.
    public var errorTextStyle: Font?

    /// Creates a style; every `nil` property takes its default.
    public init(
        backgroundColor: Color? = nil,
        cornerRadius: CGFloat? = nil,
        strokeWidth: CGFloat? = nil,
        strokeColor: Color? = nil,
        titleTextColor: Color? = nil,
        titleTextStyle: Font? = nil,
        questionTitleTextColor: Color? = nil,
        questionTitleTextStyle: Font? = nil,
        questionTextColor: Color? = nil,
        questionTextStyle: Font? = nil,
        questionHintColor: Color? = nil,
        questionBackgroundColor: Color? = nil,
        questionCornerRadius: CGFloat? = nil,
        questionStrokeWidth: CGFloat? = nil,
        questionStrokeColor: Color? = nil,
        optionTitleTextColor: Color? = nil,
        optionTitleTextStyle: Font? = nil,
        optionTextColor: Color? = nil,
        optionTextStyle: Font? = nil,
        optionHintColor: Color? = nil,
        optionBackgroundColor: Color? = nil,
        optionCornerRadius: CGFloat? = nil,
        optionStrokeWidth: CGFloat? = nil,
        optionStrokeColor: Color? = nil,
        dragIconTint: Color? = nil,
        backIconTint: Color? = nil,
        separatorColor: Color? = nil,
        submitButtonBackgroundColor: Color? = nil,
        submitButtonDisabledBackgroundColor: Color? = nil,
        submitButtonTextColor: Color? = nil,
        submitButtonTextStyle: Font? = nil,
        submitButtonCornerRadius: CGFloat? = nil,
        submitButtonStrokeWidth: CGFloat? = nil,
        submitButtonStrokeColor: Color? = nil,
        progressIndicatorColor: Color? = nil,
        errorTextColor: Color? = nil,
        errorTextStyle: Font? = nil
    ) {
        self.backgroundColor = backgroundColor
        self.cornerRadius = cornerRadius
        self.strokeWidth = strokeWidth
        self.strokeColor = strokeColor
        self.titleTextColor = titleTextColor
        self.titleTextStyle = titleTextStyle
        self.questionTitleTextColor = questionTitleTextColor
        self.questionTitleTextStyle = questionTitleTextStyle
        self.questionTextColor = questionTextColor
        self.questionTextStyle = questionTextStyle
        self.questionHintColor = questionHintColor
        self.questionBackgroundColor = questionBackgroundColor
        self.questionCornerRadius = questionCornerRadius
        self.questionStrokeWidth = questionStrokeWidth
        self.questionStrokeColor = questionStrokeColor
        self.optionTitleTextColor = optionTitleTextColor
        self.optionTitleTextStyle = optionTitleTextStyle
        self.optionTextColor = optionTextColor
        self.optionTextStyle = optionTextStyle
        self.optionHintColor = optionHintColor
        self.optionBackgroundColor = optionBackgroundColor
        self.optionCornerRadius = optionCornerRadius
        self.optionStrokeWidth = optionStrokeWidth
        self.optionStrokeColor = optionStrokeColor
        self.dragIconTint = dragIconTint
        self.backIconTint = backIconTint
        self.separatorColor = separatorColor
        self.submitButtonBackgroundColor = submitButtonBackgroundColor
        self.submitButtonDisabledBackgroundColor = submitButtonDisabledBackgroundColor
        self.submitButtonTextColor = submitButtonTextColor
        self.submitButtonTextStyle = submitButtonTextStyle
        self.submitButtonCornerRadius = submitButtonCornerRadius
        self.submitButtonStrokeWidth = submitButtonStrokeWidth
        self.submitButtonStrokeColor = submitButtonStrokeColor
        self.progressIndicatorColor = progressIndicatorColor
        self.errorTextColor = errorTextColor
        self.errorTextStyle = errorTextStyle
    }
}

// MARK: - Resolution

/// ``CometChatCreatePollStyle`` with the theme applied. Resolved once per body.
package struct ResolvedCreatePollStyle: Equatable {
    /// The form's background.
    public let backgroundColor: Color
    /// The form's corner radius; `nil` leaves it square and unclipped.
    public let cornerRadius: CGFloat?
    /// The form's border width.
    public let strokeWidth: CGFloat
    /// The form's border colour.
    public let strokeColor: Color
    /// The navigation bar title's colour.
    public let titleTextColor: Color
    /// The navigation bar title's font.
    public let titleTextStyle: Font
    /// The QUESTION header's colour.
    public let questionTitleTextColor: Color
    /// The QUESTION header's font.
    public let questionTitleTextStyle: Font
    /// The question's text colour.
    public let questionTextColor: Color
    /// The question's font.
    public let questionTextStyle: Font
    /// The question's placeholder colour.
    public let questionHintColor: Color
    /// The question box's fill.
    public let questionBackgroundColor: Color
    /// The question box's corner radius.
    public let questionCornerRadius: CGFloat
    /// The question box's border width.
    public let questionStrokeWidth: CGFloat
    /// The question box's border colour.
    public let questionStrokeColor: Color
    /// The OPTIONS header's colour.
    public let optionTitleTextColor: Color
    /// The OPTIONS header's font.
    public let optionTitleTextStyle: Font
    /// An option's text colour.
    public let optionTextColor: Color
    /// An option's font.
    public let optionTextStyle: Font
    /// An option's placeholder colour.
    public let optionHintColor: Color
    /// An option row's fill.
    public let optionBackgroundColor: Color
    /// An option row's corner radius.
    public let optionCornerRadius: CGFloat
    /// An option row's border width.
    public let optionStrokeWidth: CGFloat
    /// An option row's border colour.
    public let optionStrokeColor: Color
    /// The drag handle's tint.
    public let dragIconTint: Color
    /// Cancel's title colour.
    public let backIconTint: Color
    /// The hairline under the navigation bar.
    public let separatorColor: Color
    /// The hairline between option rows — `separatorColor` when set, else v5's inset-grouped
    /// table separator, the spec §1.3 constant `pollOptionDivider` (V5P:34-40; spec 20.5).
    public let optionDividerColor: Color
    /// Send's fill while enabled.
    public let submitButtonBackgroundColor: Color
    /// Send's fill while disabled.
    public let submitButtonDisabledBackgroundColor: Color
    /// Send's title colour while enabled.
    public let submitButtonTextColor: Color
    /// Send's title font.
    public let submitButtonTextStyle: Font
    /// Send's corner radius.
    public let submitButtonCornerRadius: CGFloat
    /// Send's border width.
    public let submitButtonStrokeWidth: CGFloat
    /// Send's border colour.
    public let submitButtonStrokeColor: Color
    /// The "Creating Poll…" alert's spinner.
    public let progressIndicatorColor: Color
    /// The error banner's text colour.
    public let errorTextColor: Color
    /// The error banner's font.
    public let errorTextStyle: Font

    // v5's elements with no Compose property — they keep v5's default look
    // (createpoll.md §5.1, "v5-only, not carried").
    /// v5 `cancelButtonTextFont` (Heading4.medium).
    public let cancelTextStyle: Font
    /// v5 `dragButtonImage` — `drag-options-icon` (CPS5:55), drawn at 24 pt.
    public let dragIcon: Image
    /// v5 `sendButtonDisabledTextColor` (neutralColor400).
    public let submitButtonDisabledTextColor: Color
    /// v5 `errorViewBackgroundColor` — `errorColor` at 10 %.
    public let errorBannerBackgroundColor: Color
    /// v5 `errorImageTintColor` (errorColor).
    public let errorIconTint: Color
    /// v5 `errorViewCornerRadius` (r2 = 8).
    public let errorBannerCornerRadius: CGFloat
    /// Whether the form's chrome — the navigation bar and the "Creating Poll…" dialog's
    /// surface — is Liquid Glass (plan E2) or v5's opaque look.
    ///
    /// Core's one gate decides it: `GlassRendering.isMaterial(renderPath:reduceTransparency:)`
    /// — the `.glass` render path, iOS 26 or later, Reduce Transparency off. It used to be
    /// `renderPath == .glass` alone, with no OS check and no Reduce Transparency check, so
    /// the progress dialog drew `.regularMaterial` on iOS 18–25 — a frosted look v5 never had
    /// and no `glassEffect` exists for — and for everyone who asked for less transparency
    /// (`CometChatCreatePoll.swift`, `progressAlert`). The navigation bar escaped the worst of
    /// it only because `cometChatGlassChrome()` re-applies the same gate inside, but it still
    /// took that modifier's `background1` on 18–25 instead of this style's `backgroundColor`.
    public let chromeBackgroundIsMaterial: Bool

    /// Resolves `s` against `theme` for `colorScheme`; `renderPath` and `reduceTransparency`
    /// decide, through `GlassRendering`, whether the form's chrome is Liquid Glass.
    public init(_ s: CometChatCreatePollStyle, theme: CometChatTheme,
                colorScheme: ColorScheme, renderPath: RenderPath,
                reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme)
        let t = theme.typography
        let r2 = theme.shapes.small                                     // v5 r2 = 8
        backgroundColor = s.backgroundColor ?? c.background1            // v5 backgroundColor01
        cornerRadius = s.cornerRadius                                   // v5 nil (CPS5:15)
        strokeWidth = s.strokeWidth ?? 0                                // v5 0 (CPS5:13)
        strokeColor = s.strokeColor ?? c.strokeLight                    // v5 borderColorLight (CPS5:14)
        // v5 sets no font on the navigation title, so it is the system's inline
        // title — 17pt semibold, `.headline`. v5's unused `titleFont` (Heading2.bold)
        // never reached the bar.
        titleTextColor = s.titleTextColor ?? c.textPrimary              // v5 titleColor
        titleTextStyle = s.titleTextStyle ?? .headline
        questionTitleTextColor = s.questionTitleTextColor ?? c.textPrimary      // v5
        questionTitleTextStyle = s.questionTitleTextStyle ?? t.heading4Regular  // v5 Heading4.regular
        questionTextColor = s.questionTextColor ?? c.textPrimary                // v5
        questionTextStyle = s.questionTextStyle ?? t.bodyMedium                 // v5 Body.medium
        questionHintColor = s.questionHintColor ?? c.textTertiary               // v5 questionPlaceholderColor
        questionBackgroundColor = s.questionBackgroundColor ?? c.background3    // v5 questionInputBoxBackground
        questionCornerRadius = s.questionCornerRadius ?? r2                     // v5 r2
        questionStrokeWidth = s.questionStrokeWidth ?? 0                        // v5 0
        questionStrokeColor = s.questionStrokeColor ?? c.strokeDefault          // v5 borderColorDefault
        optionTitleTextColor = s.optionTitleTextColor ?? c.textPrimary          // v5 optionsTitleTextColor
        optionTitleTextStyle = s.optionTitleTextStyle ?? t.heading4Regular      // v5 Heading4.regular
        optionTextColor = s.optionTextColor ?? c.textPrimary                    // v5
        optionTextStyle = s.optionTextStyle ?? t.bodyMedium                     // v5 Body.medium
        optionHintColor = s.optionHintColor ?? c.textTertiary                   // v5 optionsPlaceholderColor
        optionBackgroundColor = s.optionBackgroundColor ?? c.background3        // v5 optionsInputBoxBackground
        optionCornerRadius = s.optionCornerRadius ?? r2                         // v5 r2
        optionStrokeWidth = s.optionStrokeWidth ?? 0                            // v5 0
        optionStrokeColor = s.optionStrokeColor ?? c.strokeDefault              // v5 borderColorDefault
        dragIconTint = s.dragIconTint ?? c.iconTintSecondary                    // v5 dragButtonTintColor
        backIconTint = s.backIconTint ?? c.textSecondary                        // v5 cancelButtonTextColor
        separatorColor = s.separatorColor ?? c.strokeLight                      // v5 borderColorLight
        optionDividerColor = s.separatorColor ?? CometChatColorScheme.color(     // v5 UIColor.separator
            CometChatPalette.color(.pollOptionDivider, colorScheme == .dark ? .dark : .light))
        submitButtonBackgroundColor = s.submitButtonBackgroundColor ?? .clear   // v5 .clear
        // v5's style has no disabled background; its Send is clear either way.
        submitButtonDisabledBackgroundColor = s.submitButtonDisabledBackgroundColor ?? .clear
        submitButtonTextColor = s.submitButtonTextColor ?? c.textHighlight      // v5 textColorHighlight
        submitButtonTextStyle = s.submitButtonTextStyle ?? t.heading4Medium     // v5 Heading4.medium
        submitButtonCornerRadius = s.submitButtonCornerRadius ?? r2             // v5 r2
        submitButtonStrokeWidth = s.submitButtonStrokeWidth ?? 0                // v5 0
        submitButtonStrokeColor = s.submitButtonStrokeColor ?? .clear           // v5 .clear
        progressIndicatorColor = s.progressIndicatorColor ?? c.iconTintSecondary // v5 iconColorSecondary
        errorTextColor = s.errorTextColor ?? c.error                            // v5 errorColor
        errorTextStyle = s.errorTextStyle ?? t.bodyRegular                      // v5 Body.regular

        cancelTextStyle = t.heading4Medium
        dragIcon = Image(CometChatAsset.dragHandle)
        submitButtonDisabledTextColor = c.neutral400
        errorBannerBackgroundColor = c.error.opacity(0.1)
        errorIconTint = c.error
        errorBannerCornerRadius = r2
        // One gate, the one every other chrome surface reads (appearance spec §4.22, §4.23).
        chromeBackgroundIsMaterial = GlassRendering.isMaterial(renderPath: renderPath,
                                                               reduceTransparency: reduceTransparency)
    }
}

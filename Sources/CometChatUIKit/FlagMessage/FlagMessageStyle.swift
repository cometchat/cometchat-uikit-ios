import UIKit

/// Per-instance styling for the UIKit flag-message dialog, in UIKit's own currency.
///
/// **v5's `FlagMessageStyle`** — its fourteen fields under their v5 names, `errorTColor`
/// included — plus the Android properties v5 lacked under v5-flavoured names and v5's scrim:
/// 42 in all (surface.md §6.1). A class rather than v5's struct, so Objective-C can use it;
/// `CometChatFlagMessage.style = FlagMessageStyle()` still compiles.
///
/// Unset colours and fonts fall back to ``CometChatUIKitTheme`` when the style is applied; the
/// four dimensions carry v5's numbers. On iOS 26 the card is Liquid Glass (batch §6.1 C1):
/// ``backgroundColor`` and ``cornerRadius`` reach only the opaque card that iOS 18–25, Reduce
/// Transparency and the `.fallback` render path draw.
@objc(FlagMessageStyle)
public class FlagMessageStyle: NSObject {

    // v5's fourteen (`FlagMessageStyle.swift:13-26` on master-v5) — names unchanged, now optional
    /// The title's font. Default `heading2Bold`.
    @objc public var titleTextFont: UIFont?
    /// The title. Default `textPrimary`.
    @objc public var titleTextColor: UIColor?
    /// The description's font. Default `buttonRegular`.
    @objc public var subtitleTextFont: UIFont?
    /// The description. Default `textSecondary`.
    @objc public var subtitleTextColor: UIColor?
    /// The "Reason (Optional)" label's font. Default `buttonRegular`.
    @objc public var reasonTitleTextFont: UIFont?
    /// The "Reason (Optional)" label. Default `textPrimary`.
    @objc public var reasonTitleTextColor: UIColor?
    /// The remark's font, and the placeholder's. Default `buttonRegular`.
    @objc public var reasonTextFont: UIFont?
    /// The remark's text. Default `textPrimary`.
    @objc public var reasonTextColor: UIColor?
    /// Report's fill. Default `primary`.
    @objc public var reportButtonBackgroundColor: UIColor?
    /// Report's title. Default `white`.
    @objc public var reportButtonTintColor: UIColor?
    /// The error line. Default `error`. v5's spelling, kept — a rename breaks a v5 app.
    @objc public var errorTColor: UIColor?
    /// The error line's font. Default `buttonRegular`.
    @objc public var errorTextFont: UIFont?
    /// Report's font. Default `buttonRegular`.
    @objc public var reportButtonTextFont: UIFont?
    /// Cancel's font. Default `buttonRegular`.
    @objc public var cancelButtonTextFont: UIFont?

    // The card and the scrim — Android's, v5-flavoured
    /// The card's fill. Default `background1`. **Fallback path only** — not read when the card is Liquid Glass (iOS 26, batch §6.1 C1).
    @objc public var backgroundColor: UIColor?
    /// The card's corner radius — Android's `borderRadius`. Default 18. **Fallback path only** — the glass card keeps v5's 18.
    @objc public var cornerRadius: CGFloat = 18
    /// The card's border — Android's `strokeColor`. Default `strokeDefault`; drawn only when ``borderWidth`` is above 0.
    @objc public var borderColor: UIColor?
    /// The card's border width. Default 0 — v5's card has none.
    @objc public var borderWidth: CGFloat = 0
    /// The X. Default `iconTintPrimary`.
    @objc public var closeIconTintColor: UIColor?
    /// The dim behind the card. Default black at 40 % (v5).
    @objc public var scrimColor: UIColor?

    // The chips
    /// A reason chip's font. Default `bodyRegular`.
    @objc public var chipTextFont: UIFont?
    /// A chip's corner radius. Default 14.
    @objc public var chipCornerRadius: CGFloat = 14
    /// A chip's border width. Default 1.
    @objc public var chipBorderWidth: CGFloat = 1
    /// An unselected chip's fill. Default `background1`.
    @objc public var chipBackgroundColor: UIColor?
    /// The selected chip's fill. Default `extendedPrimary100`.
    @objc public var chipSelectedBackgroundColor: UIColor?
    /// An unselected chip's text. Default `textPrimary`.
    @objc public var chipTextColor: UIColor?
    /// The selected chip's text. Default `textHighlight`.
    @objc public var chipSelectedTextColor: UIColor?
    /// An unselected chip's border. Default `strokeDefault`.
    @objc public var chipBorderColor: UIColor?
    /// The selected chip's border. Default `extendedPrimary200`.
    @objc public var chipSelectedBorderColor: UIColor?

    // The remark field
    /// The remark field's placeholder — Android's `remarkFieldHintTextColor`. Default `textTertiary`.
    @objc public var placeholderTextColor: UIColor?
    /// The remark field's fill. Default `background2`.
    @objc public var textViewBackgroundColor: UIColor?
    /// The remark field's border. Default `strokeDefault`.
    @objc public var textViewBorderColor: UIColor?

    // The buttons
    /// Cancel's and Report's corner radius. Default 8.
    @objc public var buttonCornerRadius: CGFloat = 8
    /// The buttons' border. Default `strokeDark`; drawn only when ``buttonBorderWidth`` is above 0.
    @objc public var buttonBorderColor: UIColor?
    /// The buttons' border width. Default 0 — v5's Cancel is borderless.
    @objc public var buttonBorderWidth: CGFloat = 0
    /// Report's fill while no reason is selected, at v5's alpha 0.4. Default: ``reportButtonBackgroundColor`` (RP-D6).
    @objc public var reportButtonDisabledBackgroundColor: UIColor?
    /// Report's title while no reason is selected. Default `white`.
    @objc public var reportButtonDisabledTintColor: UIColor?
    /// Cancel's fill. Default clear.
    @objc public var cancelButtonBackgroundColor: UIColor?
    /// Cancel's title. Default `textPrimary`.
    @objc public var cancelButtonTintColor: UIColor?
    /// **Inert**, as on both Android toolkits: Cancel is never disabled (android-bugs.md B-3).
    @objc public var cancelButtonDisabledBackgroundColor: UIColor?
    /// **Inert**, as on both Android toolkits: Cancel is never disabled (android-bugs.md B-3).
    @objc public var cancelButtonDisabledTintColor: UIColor?

    // Progress
    /// The spinner that replaces Report's title while submitting. Default `white`.
    @objc public var progressIndicatorColor: UIColor?

    /// A style with every colour and font unset — each follows the theme.
    @objc public override init() { super.init() }

    /// A copy, so an instance style taken from the shared default can change without changing
    /// the default — v5's struct copied on assignment.
    @objc public func copyStyle() -> FlagMessageStyle {
        let c = FlagMessageStyle()
        c.titleTextFont = titleTextFont
        c.titleTextColor = titleTextColor
        c.subtitleTextFont = subtitleTextFont
        c.subtitleTextColor = subtitleTextColor
        c.reasonTitleTextFont = reasonTitleTextFont
        c.reasonTitleTextColor = reasonTitleTextColor
        c.reasonTextFont = reasonTextFont
        c.reasonTextColor = reasonTextColor
        c.reportButtonBackgroundColor = reportButtonBackgroundColor
        c.reportButtonTintColor = reportButtonTintColor
        c.errorTColor = errorTColor
        c.errorTextFont = errorTextFont
        c.reportButtonTextFont = reportButtonTextFont
        c.cancelButtonTextFont = cancelButtonTextFont
        c.backgroundColor = backgroundColor
        c.cornerRadius = cornerRadius
        c.borderColor = borderColor
        c.borderWidth = borderWidth
        c.closeIconTintColor = closeIconTintColor
        c.scrimColor = scrimColor
        c.chipTextFont = chipTextFont
        c.chipCornerRadius = chipCornerRadius
        c.chipBorderWidth = chipBorderWidth
        c.chipBackgroundColor = chipBackgroundColor
        c.chipSelectedBackgroundColor = chipSelectedBackgroundColor
        c.chipTextColor = chipTextColor
        c.chipSelectedTextColor = chipSelectedTextColor
        c.chipBorderColor = chipBorderColor
        c.chipSelectedBorderColor = chipSelectedBorderColor
        c.placeholderTextColor = placeholderTextColor
        c.textViewBackgroundColor = textViewBackgroundColor
        c.textViewBorderColor = textViewBorderColor
        c.buttonCornerRadius = buttonCornerRadius
        c.buttonBorderColor = buttonBorderColor
        c.buttonBorderWidth = buttonBorderWidth
        c.reportButtonDisabledBackgroundColor = reportButtonDisabledBackgroundColor
        c.reportButtonDisabledTintColor = reportButtonDisabledTintColor
        c.cancelButtonBackgroundColor = cancelButtonBackgroundColor
        c.cancelButtonTintColor = cancelButtonTintColor
        c.cancelButtonDisabledBackgroundColor = cancelButtonDisabledBackgroundColor
        c.cancelButtonDisabledTintColor = cancelButtonDisabledTintColor
        c.progressIndicatorColor = progressIndicatorColor
        return c
    }
}

import UIKit

/// Per-instance styling for the UIKit create-poll form, in UIKit's own currency.
///
/// **v5's type name** (`CreatePollStyle.swift`) with the View toolkit's
/// fields (`CometChatCreatePollStyle.kt:19-76`): v5's field name where v5 has
/// the property, the View toolkit's otherwise — the table in createpoll.md §5.1.
/// Not carried: `backgroundDrawable` (an Android `Drawable`) and `backIcon`
/// (v5's form dismisses with the text button Cancel — there is no icon to
/// apply it to; appearance spec §5).
///
/// Colours and fonts are sparse: `nil` falls back to the theme at render time,
/// the model the other UIKit styles use. Defaults are v5's values. Dimensions
/// are plain numbers, defaulting to v5's.
///
/// The question and option boxes are v5's `background3` (appearance spec 20.2),
/// not the container's background the View toolkit gives them (android-bugs.md
/// #39 — superseded by the appearance pass).
@objc(CometChatCreatePollStyle)
public class CreatePollStyle: NSObject {

    // MARK: Container

    /// The form's background. Default `background1`.
    @objc public var backgroundColor: UIColor?
    /// The form view's corner radius. v5: the view's corner
    /// (`CometChatSpacing.Radius.r3`).
    @objc public var cornerRadius: CGFloat = 12
    /// The form view's border width. The View toolkit's `strokeWidth`.
    @objc public var borderWidth: CGFloat = 0
    /// The form view's border colour. The View toolkit's `strokeColor`.
    /// Default `strokeLight`.
    @objc public var borderColor: UIColor?

    // MARK: Title

    /// The navigation bar title's colour. The View toolkit's `titleTextColor`. Default `textPrimary`.
    @objc public var titleColor: UIColor?
    /// The navigation bar title's font. The View toolkit's `titleTextAppearance`. Default the system's `.headline`.
    @objc public var titleFont: UIFont?

    // MARK: Question

    /// The QUESTION section header's colour. Default `textPrimary`.
    @objc public var questionTitleTextColor: UIColor?
    /// The QUESTION header's font. Default `heading4Regular`.
    @objc public var questionTitleTextFont: UIFont?
    /// The question's text and caret colour. Default `textPrimary`.
    @objc public var questionTextColor: UIColor?
    /// The question's font, placeholder included. Default `bodyMedium`.
    @objc public var questionTextFont: UIFont?
    /// The question's placeholder colour. The View toolkit's `questionHintColor`.
    /// Default `textTertiary`.
    @objc public var questionPlaceholderColor: UIColor?
    /// The question box's corner radius. The View toolkit's `questionCornerRadius`.
    @objc public var questionInputBoxCornerRadius: CGFloat = 8
    /// The question box's border width. The View toolkit's `questionStrokeWidth`.
    @objc public var questionInputBoxBorderWidth: CGFloat = 0
    /// The question box's border colour. The View toolkit's `questionStrokeColor`. Default `strokeDefault`.
    @objc public var questionInputBoxBorderColor: UIColor?

    // MARK: Options

    /// The OPTIONS section header's colour. Default `textPrimary`.
    @objc public var optionsTitleTextColor: UIColor?
    /// The OPTIONS header's font. Default `heading4Regular`.
    @objc public var optionsTitleTextFont: UIFont?
    /// An option's text and caret colour. Default `textPrimary`.
    @objc public var optionsTextColor: UIColor?
    /// An option's font, placeholder included. Default `bodyMedium`.
    @objc public var optionsTextFont: UIFont?
    /// An option's placeholder colour. The View toolkit's `optionHintColor`.
    /// Default `textTertiary`.
    @objc public var optionsPlaceholderColor: UIColor?
    /// The View toolkit's `optionBackgroundColor`: the option boxes' fill.
    /// Default `background3`, v5's `optionsInputBoxBackground`.
    @objc public var optionsInputBoxBackground: UIColor?
    /// An option row's corner radius. The View toolkit's `optionCornerRadius`.
    @objc public var optionsInputBoxCornerRadius: CGFloat = 8
    /// An option row's border width. The View toolkit's `optionStrokeWidth`.
    @objc public var optionsInputBoxBorderWidth: CGFloat = 0
    /// An option row's border colour. The View toolkit's `optionStrokeColor`. Default `strokeDefault`.
    @objc public var optionsInputBoxBorderColor: UIColor?

    // MARK: Icons

    /// The drag handle's tint. The View toolkit's `dragIconTint`. Default
    /// `iconTintSecondary`.
    @objc public var dragButtonTintColor: UIColor?
    /// The View toolkit's `dragIcon`. `nil` → v5's `drag-options-icon`
    /// (`CometChatAsset.dragHandle`).
    @objc public var dragButtonImage: UIImage?
    /// The View toolkit's `backIconTint`: styles **Cancel**'s title, as v5's
    /// `cancelButtonTextColor` does. Default `textSecondary`.
    @objc public var cancelButtonTextColor: UIColor?

    // MARK: Separator

    /// The table's row separators. Default: v5's — the system separator, `pollOptionDivider`.
    @objc public var separatorColor: UIColor?

    // MARK: Send (the View toolkit's submit button)

    /// Send's background while enabled. v5: clear.
    @objc public var sendButtonBackgroundColor: UIColor?
    /// Send's background while disabled. The View toolkit's name. Clear by
    /// default, as v5's Send.
    @objc public var disabledSubmitButtonBackgroundColor: UIColor?
    /// Send's corner radius.
    @objc public var sendButtonCornerRadius: CGFloat = 8
    /// Send's border width.
    @objc public var sendButtonBorderWidth: CGFloat = 0
    /// Send's border colour. Default clear.
    @objc public var sendButtonBorderColor: UIColor?
    /// Send's title while enabled. Disabled, it is v5's `neutralColor400`.
    /// Default `textHighlight`.
    @objc public var sendButtonTextColor: UIColor?
    /// Send's title font. Default `heading4Medium`.
    @objc public var sendButtonTextFont: UIFont?

    // MARK: Progress

    /// The spinner in the "Creating Poll…" alert. The View toolkit's name.
    /// Default `iconTintSecondary`.
    @objc public var progressIndicatorColor: UIColor?

    // MARK: Error

    /// The error banner's text colour. Default `error`.
    @objc public var errorTextColor: UIColor?
    /// The error banner's font. Default `bodyRegular`.
    @objc public var errorTextFont: UIFont?

    /// A style with every colour and font unset — each follows the theme.
    @objc public override init() { super.init() }

    /// A copy, so an instance style taken from the shared default
    /// (``CometChatCreatePoll/style``) can change without changing the default.
    @objc public func copyStyle() -> CreatePollStyle {
        let c = CreatePollStyle()
        for child in Mirror(reflecting: self).children {
            guard let key = child.label else { continue }
            c.setValue(value(forKey: key), forKey: key)
        }
        return c
    }
}

import UIKit

/// Per-instance styling for the UIKit message composer, in UIKit's own currency.
///
/// The View toolkit's 75 style fields (`chatuikit-kotlin …/messagecomposer/style/CometChatMessageComposerStyle.kt`
/// at ff3d94b42), named as v5's composer styles name them where v5 has the property — the
/// compact composer's first, then the regular composer's — and as the View toolkit names
/// them otherwise (surface.md §4.1; 58 take v5's name, 17 keep the View toolkit's). v5's
/// `stroke…` is `border…`; `…TextAppearance` is `…TextFont`.
///
/// Colours and fonts are sparse: `nil` falls back to ``CometChatUIKitTheme`` when the
/// style is applied — the View toolkit's theme defaults. Sizes are plain values with the
/// View toolkit's defaults, since Objective-C cannot see an optional `CGFloat`.
///
/// Defaults are iOS v5's look (appearance spec §4). The View toolkit reads twenty fields into
/// its style and never uses them (android-bugs.md #31); v5 applies the twelve it has, so they
/// are applied here too (spec §5): the eight `info…` fields, `richTextToolbarToggleIcon`,
/// `formattingToolbarCloseIcon` and its tint, and `placeholderFont`. The eight `linkDialog…`
/// fields are not carried: the link dialogs are the system alert, as in v5, which takes no
/// styling (spec §4.16, §5).
@objc(CometChatMessageComposerStyle)
public class MessageComposerStyle: NSObject {

    // MARK: Container (View: 21-24)

    /// `.singleLine` (ENG-57383): the fill of **every** shape but send — the `+` circle, the
    /// input capsule, the mic circle, the toolbar and the preview cards. Set, it replaces Liquid
    /// Glass on iOS 26. Default: glass on iOS 26, `background1` on iOS 18–25 and under Reduce
    /// Transparency. The send circle keeps its own fill (ENG-57724).
    /// `.multiLine`: the container behind the compose box. Default: `background3`. Ignored
    /// when the container is glass (plan D7).
    @objc public var backgroundColor: UIColor?
    /// `.singleLine`: an outline round **each** shape, the send circle included. Default: none on
    /// glass and on the send circle, a hairline in `strokeDefault` otherwise. `.multiLine`: the
    /// container's border. Default: clear.
    @objc public var borderColor: UIColor?
    /// `.singleLine`: each shape's outline width; `0` = no border. Unset, each shape keeps its
    /// default outline (a hairline off glass). `.multiLine`: the container's border width.
    @objc public var borderWidth: CGFloat = 0 { didSet { setSizes.insert(.borderWidth) } }
    /// `.singleLine`: **each** shape's corner radius — `-1` (the default) is fully round (a
    /// circle or a capsule), `0` square, a positive value that radius. `.multiLine`: the
    /// container's corner radius, and the glass container's; `-1` is `0`.
    @objc public var cornerRadius: CGFloat = -1

    // MARK: Compose box (View: 27-30)

    /// `.singleLine` (ENG-57383): the input capsule's fill, ahead of ``backgroundColor``; set,
    /// it replaces glass. `.multiLine`: the compose box — the rounded field around the input.
    /// Default: `background1`. Ignored on the glass path, where the container's material shows
    /// through the field (plan D7 as amended, 2026-10-05; appearance spec §4.25).
    @objc public var composeBoxBackgroundColor: UIColor?
    /// `.singleLine`: the input capsule's outline, ahead of ``borderColor``. `.multiLine`: the
    /// compose box's border. Default: `strokeDefault`.
    @objc public var composeBoxBorderColor: UIColor?
    /// `.singleLine`: the input capsule's outline width, ahead of ``borderWidth`` once set.
    /// `.multiLine`: the compose box's border width.
    @objc public var composeBoxBorderWidth: CGFloat = 1 { didSet { setSizes.insert(.composeBoxBorderWidth) } }
    /// `.singleLine`: the input capsule's corner radius, ahead of ``cornerRadius`` — `-1` (the
    /// default) leaves it to ``cornerRadius``, `0` is square, a positive value that radius.
    /// `.multiLine`: the compose box's corner radius; `-1` is v5's `8`.
    @objc public var composeBoxCornerRadius: CGFloat = -1

    // MARK: Separator (View: 33)

    /// The formatting toolbar's border — ahead of ``borderColor`` for the `.singleLine` toolbar
    /// capsule, and not drawn on glass — and the `.multiLine` row's divider. Default: `strokeLight`.
    @objc public var composerSeparatorColor: UIColor?

    // MARK: Buttons (View: 36-53)

    /// The attachment button's icon, on both rows. Default: SF Symbol `plus` in the `.singleLine`
    /// circle, `plus.circle` on the `.multiLine` row.
    @objc public var attachmentImage: UIImage?
    /// The attachment button, on both rows. Default: `iconTintSecondary`.
    @objc public var attachmentImageTint: UIColor?
    /// The microphone button's icon, on both rows — in `.singleLine`, in its own circle.
    /// Default: SF Symbol `mic`.
    @objc public var voiceRecordingImage: UIImage?
    /// The microphone button, on both rows. Default: `iconTintSecondary`.
    @objc public var voiceRecordingImageTint: UIColor?
    /// The AI button's icon. Default: v5's `ai-image` (`cc-ai`).
    @objc public var aiImage: UIImage?
    /// The AI button. Default: `iconTintSecondary`.
    @objc public var aiImageTint: UIColor?
    /// The sticker button's icon while the keyboard is closed — in `.singleLine`, inside the input
    /// capsule at its trailing edge. Default: v5's `sticker-image` (`cc-sticker`).
    @objc public var stickersImage: UIImage?
    /// The sticker button while the keyboard is closed. Default: `iconTintSecondary`.
    @objc public var stickersImageTint: UIColor?
    /// The sticker button's icon while the keyboard is open. Default: the closed icon, as v5 (`cc-sticker`).
    @objc public var stickerActiveIcon: UIImage?
    /// The sticker button while the keyboard is open. Default: `primary`.
    @objc public var stickersActiveImageTint: UIColor?

    // MARK: Send button (View: 56-61)

    /// The send button's icon, on both rows; agent chat draws an arrow instead. Default: v5's
    /// `custom-send` (`cc-send`), 20 pt in the `.singleLine` circle.
    @objc public var sendButtonImage: UIImage?
    /// `.singleLine`: the send circle's icon with nothing to send. Default: ``sendButtonImage``.
    /// `.multiLine`: declared by the View toolkit and set as the icon only when the style is
    /// applied, then replaced by the active icon on the next state change (KT:927).
    @objc public var sendButtonInactiveIcon: UIImage?
    /// The send button's fill when it can send, and while an AI reply is generating. Default: `primary`,
    /// a solid circle in `.singleLine`, never glass; in agent chat, `neutral900` (v5).
    @objc public var activeSendButtonBackgroundColor: UIColor?
    /// The send button's fill when there is nothing to send. Default: `neutral300` in the
    /// `.singleLine` circle (v5's), solid, never glass, which ``backgroundColor`` does not reach;
    /// `background4` on the `.multiLine` row. In agent chat: the other shapes' surface in
    /// `.singleLine`, `neutral300` on the `.multiLine` row (v5).
    @objc public var inactiveSendButtonBackgroundColor: UIColor?
    /// The send button's icon; in agent chat, the arrow. Default: white in the `.singleLine` circle,
    /// with or without something to send (v5's); `primaryButtonIconTint` on the `.multiLine` row and
    /// for the stop icon; the arrow `neutral50` (v5), `iconTintSecondary` on the inactive shape.
    @objc public var sendButtonImageTint: UIColor?
    /// The send button's icon while an AI reply is generating. Default: `cc-ai-stop` (Android's `cometchat_ic_stop`).
    @objc public var sendButtonStopIcon: UIImage?

    // MARK: Edit preview (View: 64-73)

    /// The edit preview's title. Default: `textPrimary`.
    @objc public var editPreviewTitleTextColor: UIColor?
    /// The edit preview's title. Default: `bodyRegular`.
    @objc public var editPreviewTitleTextFont: UIFont?
    /// The edited message's text in the preview. Default: `textSecondary`.
    @objc public var editPreviewMessageTextColor: UIColor?
    /// The edited message's text in the preview. Default: `caption1Regular`.
    @objc public var editPreviewMessageTextFont: UIFont?
    /// The edit preview's fill. Default: `background3`.
    @objc public var editPreviewBackgroundColor: UIColor?
    /// The edit preview's corner radius.
    /// `.singleLine`: the edit card's corner, once set; unset it is the cards' 16.
    @objc public var editPreviewCornerRadius: CGFloat = 4 { didSet { setSizes.insert(.editPreviewCornerRadius) } }
    /// The edit preview's border. Default: `strokeLight`.
    @objc public var editPreviewBorderColor: UIColor?
    /// The edit preview's border width.
    /// `.singleLine`: the edit card's outline width, once set.
    @objc public var editPreviewBorderWidth: CGFloat = 0 { didSet { setSizes.insert(.editPreviewBorderWidth) } }
    /// The edit preview's close button. Default: SF Symbol `xmark`.
    @objc public var editPreviewCloseIcon: UIImage?
    /// The edit preview's close button. Default: `iconTintHighlight`.
    @objc public var editPreviewCloseIconTint: UIColor?

    // MARK: Reply preview (View: 76-86)

    /// The bar beside the reply preview. Default: `strokeHighlight`.
    @objc public var messagePreviewSeparatorColor: UIColor?
    /// The reply preview's title. Default: `textHighlight`.
    @objc public var previewTitleColor: UIColor?
    /// The reply preview's title. Default: `caption1Medium`.
    @objc public var previewTitleFont: UIFont?
    /// The replied-to message's text in the preview. Default: `textSecondary`.
    @objc public var previewMessageColor: UIColor?
    /// The replied-to message's text in the preview. Default: `caption1Regular`.
    @objc public var previewMessageFont: UIFont?
    /// The reply preview's fill. Default: `background3`.
    @objc public var previewBackgroundColor: UIColor?
    /// The reply preview's corner radius.
    /// `.singleLine`: the reply card's corner, once set; unset it is the cards' 16.
    @objc public var previewCornerRadius: CGFloat = 4 { didSet { setSizes.insert(.previewCornerRadius) } }
    /// The reply preview's border. Default: `strokeLight`.
    @objc public var previewBorderColor: UIColor?
    /// The reply preview's border width.
    /// `.singleLine`: the reply card's outline width, once set.
    @objc public var previewBorderWidth: CGFloat = 0 { didSet { setSizes.insert(.previewBorderWidth) } }
    /// The reply preview's close button. Default: SF Symbol `xmark`.
    @objc public var previewCloseIcon: UIImage?
    /// The reply preview's close button. Default: `iconTintSecondary`.
    @objc public var previewCloseIconTint: UIColor?

    // MARK: Info panel (View: 89-96) — the mention-limit row, as v5 draws it (CMCS:117-121)

    /// The mention-limit row's icon. Default: SF Symbol `info.circle`.
    @objc public var infoIcon: UIImage?
    /// The mention-limit row's icon. Default: `error`.
    @objc public var infoIconTint: UIColor?
    /// The mention-limit row's text. Default: `error`.
    @objc public var infoTextColor: UIColor?
    /// The mention-limit row's text. Default: `caption1Regular`.
    @objc public var infoTextFont: UIFont?
    /// The mention-limit row's fill. Default: `background2`.
    @objc public var infoBackgroundColor: UIColor?
    /// The mention-limit row's corner radius.
    @objc public var infoCornerRadius: CGFloat = 0
    /// The mention-limit row's border. Default: clear.
    @objc public var infoBorderColor: UIColor?
    /// The mention-limit row's border width.
    @objc public var infoBorderWidth: CGFloat = 0

    // MARK: Input (View: 99-102)

    /// The input's text. Default: `textPrimary`.
    @objc public var textFieldColor: UIColor?
    /// The input's text, and its placeholder unless ``placeholderFont`` is set; scaled for
    /// Dynamic Type. Default: `bodyRegular`.
    @objc public var textFieldFont: UIFont?
    /// The input's placeholder. Default: `textTertiary`.
    @objc public var placeholderColor: UIColor?
    /// The input's placeholder, scaled for Dynamic Type as the input's is. Default: the
    /// input's font — v5 applies it (CMCS:32; CCMC:692).
    @objc public var placeholderFont: UIFont?

    // MARK: Rich-text toolbar (View: 105-108)

    /// The four toolbar fields, nested as v5's compact composer nests them (C:124).
    @objc public var richTextToolbarStyle = RichTextToolbarStyle()

    // MARK: Toggle and close (View: 111-117)

    /// The multi-line row's `Aa`. Default: `cc-rich-text-toggle` (Android's `cometchat_ic_edit`).
    @objc public var richTextToolbarToggleIcon: UIImage?
    /// The multi-line row's `Aa`. Default: `iconTintSecondary`.
    @objc public var richTextToolbarToggleIconTint: UIColor?
    /// `Aa` while the toolbar replaces the row. Default: `primary`.
    @objc public var richTextToggleIconActiveTint: UIColor?
    /// The close button before the multi-line row's toolbar. Default: `cc-close` (Android's `cometchat_ic_close`).
    @objc public var formattingToolbarCloseIcon: UIImage?
    /// The close button before the multi-line row's toolbar. Default: `iconTintSecondary`.
    @objc public var formattingToolbarCloseIconTint: UIColor?


    /// The size fields set since the style was made. Objective-C sees no optional `CGFloat`, so
    /// this is how `.singleLine` tells an integrator's `0` from the default (ENG-57383 §4). Not API.
    var setSizes: Set<SizeField> = []

    enum SizeField: Hashable {
        case borderWidth, composeBoxBorderWidth, editPreviewCornerRadius, editPreviewBorderWidth,
             previewCornerRadius, previewBorderWidth
    }

    /// A style with every colour and font `nil` — the theme's — and the default sizes.
    @objc public override init() { super.init() }

    /// A copy, so an instance style taken from the shared default can change without
    /// changing it — v5's struct was copied on assignment.
    @objc public func copyStyle() -> MessageComposerStyle {
        let c = MessageComposerStyle()
        for key in Self.propertyKeys { c.setValue(value(forKey: key), forKey: key) }
        c.richTextToolbarStyle = richTextToolbarStyle.copyStyle()
        c.setSizes = setSizes
        return c
    }

    /// Every stored property but the nested toolbar style — for ``copyStyle()`` and tests.
    static let propertyKeys: [String] = [
        "backgroundColor", "borderColor", "borderWidth", "cornerRadius",
        "composeBoxBackgroundColor", "composeBoxBorderColor", "composeBoxBorderWidth", "composeBoxCornerRadius",
        "composerSeparatorColor",
        "attachmentImage", "attachmentImageTint", "voiceRecordingImage", "voiceRecordingImageTint",
        "aiImage", "aiImageTint", "stickersImage", "stickersImageTint", "stickerActiveIcon", "stickersActiveImageTint",
        "sendButtonImage", "sendButtonInactiveIcon", "activeSendButtonBackgroundColor",
        "inactiveSendButtonBackgroundColor", "sendButtonImageTint", "sendButtonStopIcon",
        "editPreviewTitleTextColor", "editPreviewTitleTextFont", "editPreviewMessageTextColor",
        "editPreviewMessageTextFont", "editPreviewBackgroundColor", "editPreviewCornerRadius",
        "editPreviewBorderColor", "editPreviewBorderWidth", "editPreviewCloseIcon", "editPreviewCloseIconTint",
        "messagePreviewSeparatorColor", "previewTitleColor", "previewTitleFont", "previewMessageColor",
        "previewMessageFont", "previewBackgroundColor", "previewCornerRadius", "previewBorderColor",
        "previewBorderWidth", "previewCloseIcon", "previewCloseIconTint",
        "infoIcon", "infoIconTint", "infoTextColor", "infoTextFont", "infoBackgroundColor", "infoCornerRadius",
        "infoBorderColor", "infoBorderWidth",
        "textFieldColor", "textFieldFont", "placeholderColor", "placeholderFont",
        "richTextToolbarToggleIcon", "richTextToolbarToggleIconTint", "richTextToggleIconActiveTint",
        "formattingToolbarCloseIcon", "formattingToolbarCloseIconTint",
    ]
}

/// The four rich-text toolbar fields (View: 105-108), under v5's
/// `RichTextToolbarStyle` names (`Shared/Views/RichTextToolbar/RichTextToolbarStyle.swift`).
/// v5's other twelve toolbar fields have no View-toolkit counterpart and are not carried.
@objc(CometChatRichTextToolbarStyle)
public class RichTextToolbarStyle: NSObject {
    /// The toolbar's fill. Default: `background2`.
    @objc public var backgroundColor: UIColor?
    /// A format button at rest. Default: `iconTintSecondary`.
    @objc public var iconTintColor: UIColor?
    /// An active format's icon. Default: `neutral900`.
    @objc public var activeIconTintColor: UIColor?
    /// An active format's background. Default: `neutral300`.
    @objc public var activeButtonBackgroundColor: UIColor?

    /// A style with every colour `nil` — the theme's.
    @objc public override init() { super.init() }

    /// A copy, so the composer style's copy does not share its toolbar style.
    @objc public func copyStyle() -> RichTextToolbarStyle {
        let c = RichTextToolbarStyle()
        c.backgroundColor = backgroundColor
        c.iconTintColor = iconTintColor
        c.activeIconTintColor = activeIconTintColor
        c.activeButtonBackgroundColor = activeButtonBackgroundColor
        return c
    }
}

/// The mention suggestion list — v5's `SuggestionViewStyle` (`TextFormatter/View/SuggestionViewStyle.swift`)
/// with the View toolkit's list fields v5 lacks (`CometChatSuggestionListStyle.kt:18-29`).
@objc(CometChatSuggestionViewStyle)
public class SuggestionViewStyle: NSObject {
    /// The list's fill. Default: `background1`.
    @objc public var backgroundColor: UIColor?
    /// The list's border. Default: `strokeLight`.
    @objc public var borderColor: UIColor?
    /// The list's border width.
    @objc public var borderWidth: CGFloat = 1
    /// The list's corner radius.
    @objc public var cornerRadius: CGFloat = 16
    /// A row's name. Default: `heading4Medium`.
    @objc public var textFont: UIFont?
    /// A row's name. Default: `textPrimary`.
    @objc public var textColor: UIColor?
    /// A row's second line (the mention-all info). Default: `buttonRegular`.
    @objc public var infoTextFont: UIFont?
    /// A row's second line. Default: `textSecondary`.
    @objc public var infoTextColor: UIColor?

    /// A style with every colour and font `nil` — the theme's — and the default sizes.
    @objc public override init() { super.init() }
}

/// How mentions look in the composer — v5's `MentionTextStyle` (`TextFormatter/MentionTextStyle.swift`):
/// a mention of someone else, and of the logged-in user (and mention-all, which Android
/// styles as a self mention). The View toolkit's `setMentionTextStyle` (KT:6178).
@objc(CometChatMentionTextStyle)
public class MentionTextStyle: NSObject {
    /// A mention of someone else. Default: `primary`.
    @objc public var textColor: UIColor?
    /// A mention of someone else. Default: the input's font.
    @objc public var textFont: UIFont?
    /// A mention of someone else, drawn at 20 % (`NonEditableSpan.BACKGROUND_ALPHA`). Default: none (v5, MENT:26-35).
    @objc public var textBackgroundColor: UIColor?
    /// A mention of the logged-in user, or mention-all. Default: `warning`.
    @objc public var loggedInUserTextColor: UIColor?
    /// A mention of the logged-in user, or mention-all. Default: the input's font.
    @objc public var loggedInUserTextFont: UIFont?
    /// A mention of the logged-in user, or mention-all, at the same alpha. Default: none (v5).
    @objc public var loggedInUserTextBackgroundColor: UIColor?

    /// A style with every colour and font `nil` — the theme's.
    @objc public override init() { super.init() }
}

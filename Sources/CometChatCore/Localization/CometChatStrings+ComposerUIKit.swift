import Foundation

// The View toolkit's composer strings the UIKit composer adds — Android's keys and
// translations (chatuikit-kotlin `values*/strings.xml` at ff3d94b42). A file of its own so
// the composer's branches do not collide in `CometChatStrings.swift`.

extension CometChatStrings {
    // The selection menu's four items (KT:1342-1345).
    /// The text view's selection-menu item, "Bold" — `cometchat_bold`.
    public static var composerBold: String { s("cometchat_bold", "Bold") }
    /// The text view's selection-menu item, "Italic" — `cometchat_italic`.
    public static var composerItalic: String { s("cometchat_italic", "Italic") }
    /// The text view's selection-menu item, "Strikethrough" — `cometchat_strikethrough`.
    public static var composerStrikethrough: String { s("cometchat_strikethrough", "Strikethrough") }
    /// The text view's selection-menu item, "Inline Code" — `cometchat_inline_code`.
    public static var composerInlineCode: String { s("cometchat_inline_code", "Inline Code") }

    /// A camera capture that left no file, with multiple attachments off (KT:2888-2892).
    /// "doesn't exists" is Android's text, verbatim.
    public static var composerFileNotExist: String { s("cometchat_file_not_exist", "File doesn't exists") }

    /// The edit preview's title, "Edit Message" — `cometchat_edit_message`
    /// (`cometchat_message_composer.xml`, `tvEditPreviewTitle`).
    public static var composerEditMessage: String { s("cometchat_edit_message", "Edit Message") }

    // The reply preview's labels (KT:4696-4751) — keys the previews already ship.
    /// The reply preview's title when the replied-to message is your own, "You" — `cometchat_you`.
    public static var composerYou: String { s("cometchat_you", "You") }
    /// The reply preview's text for a deleted text message, "This message was deleted" —
    /// `cometchat_this_message_deleted`.
    public static var composerThisMessageDeleted: String {
        s("cometchat_this_message_deleted", "This message was deleted")
    }
    /// The reply preview's text for a sticker message, "Sticker" — `cometchat_message_sticker`.
    public static var composerMessageSticker: String { s("cometchat_message_sticker", "Sticker") }
    /// The reply preview's text for a location message, "Location" — `cometchat_message_location`.
    public static var composerMessageLocation: String { s("cometchat_message_location", "Location") }
    /// The reply preview's text for a meeting message, "Meeting" — `cometchat_meeting`.
    public static var composerMeeting: String { s("cometchat_meeting", "Meeting") }
    /// The reply preview's text for a card message with no text, "Card" — `cometchat_message_card`.
    public static var composerMessageCard: String { s("cometchat_message_card", "Card") }

    /// "N Images" / "N Videos" / "N Audio" / "N Files" — `message.preview.n_images`, `_n_videos`,
    /// `_n_audio` or `_n_files` (`MultiAttachmentUtils.countLabel`, `MultiAttachmentUtils.kt:124-130`).
    /// The reply and edit previews' label for a multi-attachment message. `type` is the message
    /// type (`image`, `video`, `audio`; anything else counts as files), `count` the attachments.
    public static func composerAttachmentCount(type: String?, count: Int) -> String {
        let format: String
        switch type?.lowercased() {
        case "image": format = s("message.preview.n_images", "%lld Images")
        case "video": format = s("message.preview.n_videos", "%lld Videos")
        case "audio": format = s("message.preview.n_audio", "%lld Audio")
        default: format = s("message.preview.n_files", "%lld Files")
        }
        return String(format: format, locale: .current, Int64(count))
    }
}

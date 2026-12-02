import Foundation

// The message composer's formatting strings — Android's keys and translations
// (chatuikit-compose `values*/strings.xml` at ff3d94b42), used by the toolbar
// (`CometChatRichTextToolbar.kt`), the link dialog (`CometChatLinkEditDialog.kt`) and
// the link popup (`CometChatLinkPopupDialog.kt`). A file of its own so the composer's
// parallel branches do not collide in `CometChatStrings.swift`.

extension CometChatStrings {
    // Toolbar
    /// The formatting toolbar's accessibility label, "Rich Text Toolbar" —
    /// `cometchat_a11y_rich_text_toolbar`.
    public static var composerRichTextToolbar: String {
        s("cometchat_a11y_rich_text_toolbar", "Rich Text Toolbar")
    }
    /// The toolbar's close button, "Close formatting toolbar" —
    /// `cometchat_a11y_close_formatting_toolbar`.
    public static var composerCloseFormattingToolbar: String {
        s("cometchat_a11y_close_formatting_toolbar", "Close formatting toolbar")
    }
    /// The toolbar's bold button, "Bold" — `cometchat_a11y_bold`.
    public static var composerA11yBold: String { s("cometchat_a11y_bold", "Bold") }
    /// The toolbar's italic button, "Italic" — `cometchat_a11y_italic`.
    public static var composerA11yItalic: String { s("cometchat_a11y_italic", "Italic") }
    /// The toolbar's underline button, "Underline" — `cometchat_a11y_underline`.
    public static var composerA11yUnderline: String { s("cometchat_a11y_underline", "Underline") }
    /// The toolbar's strikethrough button, "Strikethrough" — `cometchat_a11y_strikethrough`.
    public static var composerA11yStrikethrough: String { s("cometchat_a11y_strikethrough", "Strikethrough") }
    /// The toolbar's link button, "Link" — `cometchat_a11y_link`.
    public static var composerA11yLink: String { s("cometchat_a11y_link", "Link") }
    /// The toolbar's numbered-list button, "Numbered List" — `cometchat_a11y_numbered_list`.
    public static var composerA11yNumberedList: String { s("cometchat_a11y_numbered_list", "Numbered List") }
    /// The toolbar's bullet-list button, "Bullet List" — `cometchat_a11y_bullet_list`.
    public static var composerA11yBulletList: String { s("cometchat_a11y_bullet_list", "Bullet List") }
    /// The toolbar's blockquote button, "Blockquote" — `cometchat_a11y_blockquote`.
    public static var composerA11yBlockquote: String { s("cometchat_a11y_blockquote", "Blockquote") }
    /// The toolbar's inline-code button, "Inline Code" — `cometchat_a11y_inline_code`.
    public static var composerA11yInlineCode: String { s("cometchat_a11y_inline_code", "Inline Code") }
    /// The toolbar's code-block button, "Code Block" — `cometchat_a11y_code_block`.
    public static var composerA11yCodeBlock: String { s("cometchat_a11y_code_block", "Code Block") }

    // Link dialog and popup
    /// The link dialog's title when adding a link, "Add Link" — `cometchat_add_link`.
    public static var composerAddLink: String { s("cometchat_add_link", "Add Link") }
    /// The link dialog's title when editing a link, "Edit Link" — `cometchat_edit_link`.
    public static var composerEditLink: String { s("cometchat_edit_link", "Edit Link") }
    /// The link dialog's text field label, "Text" — `cometchat_text`.
    public static var composerLinkText: String { s("cometchat_text", "Text") }
    /// "Link" — `cometchat_link`. The link dialog's URL field label and the link popup's title.
    public static var composerLink: String { s("cometchat_link", "Link") }
    /// "Close" — `cometchat_close`. The link dialog's close button, and the error alert's.
    public static var composerClose: String { s("cometchat_close", "Close") }
    /// The link dialog's Save button, "Save" — `cometchat_save`.
    public static var composerSave: String { s("cometchat_save", "Save") }
    /// "Remove" — `cometchat_remove`. The link dialog's and the link popup's Remove button.
    public static var composerRemove: String { s("cometchat_remove", "Remove") }
    /// The link popup's Edit button, "Edit" — `cometchat_edit`.
    public static var composerEdit: String { s("cometchat_edit", "Edit") }
    /// The link dialog's accessibility label, "Link Edit Dialog" — `cometchat_a11y_link_edit_dialog`.
    public static var composerLinkEditDialog: String {
        s("cometchat_a11y_link_edit_dialog", "Link Edit Dialog")
    }
    /// The link popup's accessibility label, "Link Popup Dialog" —
    /// `cometchat_a11y_link_popup_dialog`.
    public static var composerLinkPopupDialog: String {
        s("cometchat_a11y_link_popup_dialog", "Link Popup Dialog")
    }
}

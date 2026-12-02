import Foundation

// The file bubble's strings (bubbles.md §4.5, B9) — Android's keys and translations
// (chatuikit-compose `values*/strings.xml` at ff3d94b42), imported with
// `scripts/import-android-strings.py`. A file of its own so the list's parallel branches do not
// collide. The file name is the attachment's; the size line is `FileBubbleContent.subtitle`.

extension CometChatStrings {
    /// The collapsed stack's toggle, "Show +N more" — `cometchat_show_n_more`
    /// (Compose `CometChatFilesBubble.kt:226`).
    public static func fileListShowMore(_ hidden: Int) -> String {
        String(format: s("cometchat_show_n_more", "Show +%1$d more"), hidden)
    }
    /// The expanded stack's toggle — `cometchat_show_less` (`CometChatFilesBubble.kt:225`).
    public static var fileListShowLess: String { s("cometchat_show_less", "Show less") }
    /// A card's download icon, read aloud — `cometchat_a11y_download_file`
    /// (`CometChatFilesBubble.kt:207`, `CometChatFileBubble.kt:315`).
    public static var downloadFileAccessibility: String { s("cometchat_a11y_download_file", "Download file") }
    /// A card's type glyph, read aloud, with Compose's `FileType.name` ("PDF", "DOC", "UNKNOWN"…)
    /// — `cometchat_a11y_file_type` (`CometChatFilesBubble.kt:178`, `CometChatFileBubble.kt:282`).
    public static func fileTypeAccessibility(_ typeName: String) -> String {
        String(format: s("cometchat_a11y_file_type", "File type: %1$@"), typeName)
    }
    /// The legacy file bubble, read aloud — `cometchat_a11y_file_message_with_file_s`
    /// (`CometChatFileBubble.kt:138`). The plural bubble has no description of its own.
    public static func fileMessageAccessibility(fileCount: Int) -> String {
        String(format: s("cometchat_a11y_file_message_with_file_s", "File message with %1$@ file(s)"),
               String(fileCount))
    }

    /// The legacy bubble's "Download All" button — Compose's parameter default
    /// `downloadAllButtonText = "Download All"` (`CometChatFileBubble.kt:132`), which the
    /// message overload never overrides: hardcoded English in every locale, not a key
    /// (android-bugs.md L137). Here, not in the view, so the bubble holds no string (B9).
    public static var fileDownloadAll: String { "Download All" }
    /// The legacy bubble's name for a message with no attachment — Compose's hardcoded
    /// `"Unknown file"` (`CometChatFileBubble.kt:150`), English in every locale (L137).
    public static var fileUnknownName: String { "Unknown file" }
}

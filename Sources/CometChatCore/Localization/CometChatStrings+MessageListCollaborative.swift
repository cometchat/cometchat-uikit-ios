import Foundation

// The collaborative bubble's strings (bubbles.md §4.12, B9) — Android's keys and translations
// (chatuikit-compose `values*/strings.xml` at ff3d94b42), imported with
// `scripts/import-android-strings.py`. The titles reuse the attachment menu's
// `cometchat_collaborative_doc` / `cometchat_collaborative_whiteboard`
// (`composerCollaborativeDocument` / `composerCollaborativeWhiteboard`). What a bubble shows is the
// mapper's (`MessageText.collaborative…`, built by `CollaborativeMessage`); these are its defaults.

extension CometChatStrings {
    /// A collaborative document's default subtitle — `cometchat_open_document_to_edit_content_together`
    /// (`CometChatCollaborativeBubble.kt:318`; Kotlin `collaborativebubble/CometChatCollaborativeBubble.kt:275`).
    public static var collaborativeDocumentSubtitle: String {
        s("cometchat_open_document_to_edit_content_together", "Open document to edit content together")
    }
    /// A collaborative whiteboard's default subtitle — `cometchat_open_whiteboard_to_edit_content_together`
    /// (`:323`; Kotlin `:331`).
    public static var collaborativeWhiteboardSubtitle: String {
        s("cometchat_open_whiteboard_to_edit_content_together", "Open whiteboard to edit content together")
    }
    /// A collaborative document's default button — `cometchat_open_document` (`:319`; Kotlin `:276`).
    public static var collaborativeOpenDocument: String { s("cometchat_open_document", "Open Document") }
    /// A collaborative whiteboard's default button — `cometchat_open_whiteboard` (`:324`; Kotlin `:334`).
    public static var collaborativeOpenWhiteboard: String { s("cometchat_open_whiteboard", "Open Whiteboard") }

    /// The bubble read aloud, "Collaborative <type>: <title>" — `cometchat_a11y_collaborative`
    /// (`CometChatCollaborativeBubble.kt:153`). Compose passes the type's English name
    /// (`CollaborativeType.composeName`; android-bugs.md L170).
    public static func collaborativeAccessibility(_ type: String, _ title: String) -> String {
        String(format: s("cometchat_a11y_collaborative", "Collaborative %1$@: %2$@"), type, title)
    }
}

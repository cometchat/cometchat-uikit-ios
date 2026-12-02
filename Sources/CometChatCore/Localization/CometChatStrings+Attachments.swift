import Foundation

// The composer's attachment strings — Android's keys and translations (chatuikit-compose
// `values*/strings.xml` at ff3d94b42): the menu's titles (MC:1376-1391), the tray's
// labels (`CometChatAttachmentTile.kt`), and the cap's two toasts (MC:864-879). A file of
// its own so the composer's parallel branches do not collide in `CometChatStrings.swift`.
// `cometchat_poll`, `cometchat_collaborative_whiteboard`, `cometchat_something_went_wrong`
// and `cometchat_close` were already in the catalog.

extension CometChatStrings {

    // MARK: The menu (MC:1376-1391)

    /// The attachment menu's camera item, "Camera" — `cometchat_camera`.
    public static var composerCamera: String { s("cometchat_camera", "Camera") }
    /// The attachment menu's photo item, "Attach Image" — `cometchat_attach_image`.
    public static var composerAttachImage: String { s("cometchat_attach_image", "Attach Image") }
    /// The attachment menu's video item, "Attach Video" — `cometchat_attach_video`.
    public static var composerAttachVideo: String { s("cometchat_attach_video", "Attach Video") }
    /// The attachment menu's audio item, "Attach Audio" — `cometchat_attach_audio`.
    public static var composerAttachAudio: String { s("cometchat_attach_audio", "Attach Audio") }
    /// The attachment menu's document item, "Attach Document" — `cometchat_attach_document`.
    public static var composerAttachDocument: String { s("cometchat_attach_document", "Attach Document") }
    /// The attachment menu's collaborative-document item, "Collaborative Document" —
    /// `cometchat_collaborative_doc`.
    public static var composerCollaborativeDocument: String {
        s("cometchat_collaborative_doc", "Collaborative Document")
    }
    /// "Collaborative Whiteboard" — `cometchat_collaborative_whiteboard`. The attachment
    /// menu's whiteboard item, and the UIKit reply preview's text for a whiteboard message.
    public static var composerCollaborativeWhiteboard: String {
        s("cometchat_collaborative_whiteboard", "Collaborative Whiteboard")
    }

    // MARK: The cap (MC:860-884, 1041-1050)

    /// Toast "You can select up to <count> more files" — `cometchat_attachment_remaining_slots`.
    /// Shown as the audio or document picker opens; `count` is the slots left in the tray.
    public static func attachmentRemainingSlots(_ count: Int) -> String {
        String(format: s("cometchat_attachment_remaining_slots", "You can select up to %1$@ more files"),
               String(count))
    }

    /// Toast "You can attach up to <max> files" — `cometchat_attachment_count_exceeded`.
    /// Shown when the tray is full, or picks were trimmed; `max` is the attachment cap.
    public static func attachmentCountExceeded(_ max: Int) -> String {
        String(format: s("cometchat_attachment_count_exceeded", "You can attach up to %1$@ files"), String(max))
    }

    // MARK: The tray (`CometChatAttachmentTile.kt`)

    /// A tray tile's status when its upload was rejected, "Upload failed" —
    /// `cometchat_attachment_upload_failed`.
    public static var attachmentUploadFailed: String { s("cometchat_attachment_upload_failed", "Upload failed") }
    /// A tray tile's status when its upload failed, "Tap to retry" — `cometchat_attachment_tap_to_retry`.
    public static var attachmentTapToRetry: String { s("cometchat_attachment_tap_to_retry", "Tap to retry") }
    /// A tray tile's status while it uploads, "Uploading…" — `cometchat_attachment_uploading`.
    public static var attachmentUploading: String { s("cometchat_attachment_uploading", "Uploading…") }
    /// An audio tile's play button (UIKit), "Play" — `cometchat_attachment_play`.
    public static var attachmentPlay: String { s("cometchat_attachment_play", "Play") }
    /// An audio tile's play button while playing (UIKit), "Pause" — `cometchat_attachment_pause`.
    public static var attachmentPause: String { s("cometchat_attachment_pause", "Pause") }
    /// Compose's key, kept for parity: its retry badge's content description
    /// (`CometChatAttachmentTile.kt:656`). Unread here — the tile is one accessibility
    /// element, labelled by ``attachmentTileDescription(_:_:)``.
    public static var attachmentRetry: String { s("cometchat_attachment_retry", "Retry") }
    /// A tile's ✕ badge while it uploads, "Cancel" — `cometchat_attachment_cancel`.
    public static var attachmentCancel: String { s("cometchat_attachment_cancel", "Cancel") }
    /// A tile's ✕ badge once it is not uploading, "Remove" — `cometchat_attachment_remove`.
    public static var attachmentRemove: String { s("cometchat_attachment_remove", "Remove") }

    /// A tile read as one element: "<name>, <status>" — `cometchat_attachment_tile_description`
    /// (`CometChatAttachmentTile.kt:131-135`). `name` is the file name; `status` is the tile's
    /// status text, empty once uploaded.
    public static func attachmentTileDescription(_ name: String, _ status: String) -> String {
        String(format: s("cometchat_attachment_tile_description", "%1$@, %2$@"), name, status)
    }
}

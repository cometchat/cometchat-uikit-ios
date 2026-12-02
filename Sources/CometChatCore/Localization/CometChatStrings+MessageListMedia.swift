import Foundation

// The image and video bubbles' accessibility strings — Android's keys and translations
// (chatuikit-compose `values*/strings.xml` at ff3d94b42). "Failed to load" is not here: it is the
// mapper's `MessageText.mediaLoadFailed`, Compose's hardcoded English on the SwiftUI side
// (android-bugs.md L19).

extension CometChatStrings {
    /// The grid bubble's description — `cometchat_a11y_media_message_with_items`
    /// ("%1$s message with %2$s item(s)", `MultiAttachmentBubbleUtils.kt:285-289`), with
    /// ``mediaImageLabel`` or ``mediaVideoLabel`` as the kind.
    public static func mediaMessage(kind: String, items: Int) -> String {
        String(format: s("cometchat_a11y_media_message_with_items", "%1$@ message with %2$@ item(s)"),
               kind, String(items))
    }
    /// The image grid's kind, and an image tile with no file name — `cometchat_a11y_image`.
    public static var mediaImageLabel: String { s("cometchat_a11y_image", "Image") }
    /// The video grid's kind — `cometchat_a11y_video_label`.
    public static var mediaVideoLabel: String { s("cometchat_a11y_video_label", "Video") }
    /// A video tile's poster — `cometchat_a11y_video_2` (`MultiAttachmentBubbleUtils.kt:645`).
    public static var mediaVideo: String { s("cometchat_a11y_video_2", "Video") }
    /// A broken tile with no file name — `cometchat_a11y_unsupported_attachment` (`:510`).
    public static var unsupportedAttachment: String {
        s("cometchat_a11y_unsupported_attachment", "Unsupported attachment")
    }
    /// A video tile's play badge — `cometchat_a11y_play` (`:670`).
    public static var mediaPlay: String { s("cometchat_a11y_play", "Play") }

    // With `enableMultipleAttachments` off — the legacy bubbles.

    /// `cometchat_a11y_image_message_with_image_s` (`CometChatImageBubble.kt:105`).
    public static func imageMessage(images: Int) -> String {
        String(format: s("cometchat_a11y_image_message_with_image_s", "Image message with %1$@ image(s)"), String(images))
    }
    /// `cometchat_a11y_video_message_with_video_s` (`CometChatVideoBubble.kt:165`).
    public static func videoMessage(videos: Int) -> String {
        String(format: s("cometchat_a11y_video_message_with_video_s", "Video message with %1$@ video(s)"), String(videos))
    }
    /// A legacy grid image, numbered from 1 — `cometchat_a11y_image_2` (`CometChatImageBubble.kt:556`).
    public static func imageNumbered(_ number: Int) -> String {
        String(format: s("cometchat_a11y_image_2", "Image %1$@"), String(number))
    }
    /// A legacy grid video, numbered from 1 — `cometchat_a11y_video` (`CometChatVideoBubble.kt:629`).
    public static func videoNumbered(_ number: Int) -> String {
        String(format: s("cometchat_a11y_video", "Video %1$@"), String(number))
    }
    /// The legacy single video's poster — `cometchat_a11y_video_thumbnail` (`CometChatVideoBubble.kt:409`).
    public static var videoThumbnail: String { s("cometchat_a11y_video_thumbnail", "Video thumbnail") }
}

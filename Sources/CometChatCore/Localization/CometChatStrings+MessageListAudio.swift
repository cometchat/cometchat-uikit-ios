import Foundation

// The audio and voice-note bubbles' strings (bubbles.md §4.4, B9) — Android's keys and translations
// (chatuikit-compose `values*/strings.xml` at ff3d94b42), imported with
// `scripts/import-android-strings.py`. A file of its own so the list's parallel branches do not
// collide. Reused from the other bubbles, not repeated here: "Play" (`mediaPlay`), "Audio waveform"
// (`a11yAudioWaveform`), "Unsupported attachment" (`unsupportedAttachment`), and the stack's
// "Show +N more" / "Show less" (`fileListShowMore`, `fileListShowLess` — the same keys Compose's
// `AudioExpandToggle` reads, `CometChatAudiosBubble.kt:522-523`).

extension CometChatStrings {
    /// The single-audio and voice-note bubble, read aloud — `cometchat_a11y_audio_message`
    /// (`CometChatAudioBubble.kt:101`, `:203`).
    public static var audioMessageAccessibility: String { s("cometchat_a11y_audio_message", "Audio message") }
    /// The play button while the file downloads — `cometchat_a11y_downloading` (`:222`).
    public static var audioDownloadingAccessibility: String { s("cometchat_a11y_downloading", "Downloading") }
    /// The play button while the player prepares — `cometchat_a11y_loading_short` (`:223`).
    public static var audioLoadingAccessibility: String { s("cometchat_a11y_loading_short", "Loading") }
    /// The play button while playing — `cometchat_a11y_pause` (`:224`; `CometChatAudiosBubble.kt:332`).
    public static var audioPause: String { s("cometchat_a11y_pause", "Pause") }
    /// An audio card's download icon — `cometchat_a11y_download_audio` (`CometChatAudiosBubble.kt:370`).
    public static var downloadAudioAccessibility: String { s("cometchat_a11y_download_audio", "Download audio") }
    /// A broken card's download icon — `cometchat_a11y_download_attachment` (`CometChatAudiosBubble.kt:443`).
    public static var downloadAttachmentAccessibility: String {
        s("cometchat_a11y_download_attachment", "Download attachment")
    }

    /// An audio card's time line while its file downloads — Compose's literal `"Downloading…"`
    /// (`CometChatAudiosBubble.kt:359`), not a string resource: English in every locale
    /// (android-bugs.md L141). Here, not in the view, so the bubble holds no string (B9).
    public static var audioCardDownloading: String { "Downloading\u{2026}" }
}

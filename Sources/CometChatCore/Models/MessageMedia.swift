import Foundation

// The image and video bubbles' rules as values (bubbles.md §4.2, §4.3, B3; message-list/bubble-media).
// Behaviour is Android v6's at ff3d94b42 — Compose's `MultiAttachmentBubbleUtils.kt` (MABU),
// `CometChatImageBubble.kt` / `CometChatVideoBubble.kt` (the legacy bubbles) and
// `InternalContentRenderer.kt` (ICR) for the SwiftUI toolkit; the Kotlin toolkit's
// `imagebubble/` / `videobubble/` for the UIKit one. The look is v5's and lives in the views.

// MARK: - The attachments a media message carries

/// A media message's attachments as the SDK holds them — the three places Android reads, and
/// the thumbnail extension's URL. The mapper fills it from the `MediaMessage`; a bubble picks
/// the list its mode reads (B3).
///
/// A media message's caption is ``ChatMessage/text``.
public struct MessageMedia: Hashable, Sendable {
    /// `MediaMessage.getAttachments()` — the SDK's list.
    public let attachments: [ChatAttachment]
    /// `metadata.attachments[]` — the older multi-attachment shape (MABU `:123-143`).
    public let metadataAttachments: [ChatAttachment]
    /// `MediaMessage.getAttachment()` — the single attachment.
    public let attachment: ChatAttachment?
    /// The Thumbnail Generation extension's `url_medium`, its `fat` token stripped
    /// (``thumbnailURL(urlMedium:)``). Generated from the first attachment, so it stands in for
    /// tile 0 only (MABU `:240-256`).
    public let thumbnailURL: URL?

    /// `metadata.path` — the sender's local copy of the file, which a file tap opens first when it
    /// exists (Compose `openFileAttachment`, `InternalContentRenderer.kt:518-545`). `nil` when absent
    /// or empty.
    public let localPath: String?

    public init(attachments: [ChatAttachment] = [], metadataAttachments: [ChatAttachment] = [],
                attachment: ChatAttachment? = nil, thumbnailURL: URL? = nil, localPath: String? = nil) {
        self.attachments = attachments
        self.metadataAttachments = metadataAttachments
        self.attachment = attachment
        self.thumbnailURL = thumbnailURL
        self.localPath = localPath
    }

    /// The grid's list — Compose's `resolveAttachments` (MABU `:117-121`): the SDK's list, else
    /// the metadata list, else the single attachment. The mapper sets ``ChatMessage/attachments``
    /// to it.
    public var resolvedAttachments: [ChatAttachment] {
        if !attachments.isEmpty { return attachments }
        if !metadataAttachments.isEmpty { return metadataAttachments }
        return attachment.map { [$0] } ?? []
    }

    /// The legacy bubbles' list, with `enableMultipleAttachments` off (B3, android-bugs.md L22):
    /// **never the SDK's list**. SwiftUI, as Compose: the metadata list when non-empty, else the
    /// single attachment (`CometChatImageBubble.kt:216-226`, `CometChatVideoBubble.kt:257-267`).
    /// UIKit, as Kotlin: the metadata list only when it holds more than one, else the single
    /// attachment (`imagebubble/CometChatImageBubble.kt:306-317`, `videobubble/CometChatVideoBubble.kt:363-376`).
    public func legacyAttachments(_ behavior: MediaBubbleBehavior) -> [ChatAttachment] {
        if metadataAttachments.count >= behavior.legacyMetadataMinimum { return metadataAttachments }
        return attachment.map { [$0] } ?? []
    }

    /// `url_medium` with the SDK's `fat=` token cut off — it breaks the CloudFront signature
    /// (MABU `:258-266`). `nil` for a missing or empty value.
    public static func thumbnailURL(urlMedium: String?) -> URL? {
        guard var raw = urlMedium, !raw.isEmpty else { return nil }
        if let amp = raw.range(of: "&fat="), amp.lowerBound > raw.startIndex {
            raw = String(raw[..<amp.lowerBound])
        } else if let query = raw.range(of: "?fat="), query.lowerBound > raw.startIndex {
            raw = String(raw[..<query.lowerBound])
        }
        return URL(string: raw)
    }
}

// MARK: - Kind

/// Which grid a media bubble draws.
public enum MediaBubbleKind: Hashable, Sendable {
    case image, video

    /// The kind a message draws with, or `nil` for any other message.
    public init?(_ kind: MessageKind) {
        switch kind {
        case .image: self = .image
        case .video: self = .video
        default: return nil
        }
    }
}

extension ChatAttachment {
    /// Whether this attachment renders as real media in a grid of `kind` — Compose's
    /// `matchesGridKind`: its MIME, lowercased, starts with `image/` or `video/` (MABU `:145-157`).
    /// Anything else stays in the grid as a broken tile, so tile *i* is viewer page *i*.
    public func matches(_ kind: MediaBubbleKind) -> Bool {
        let mime = mimeType.lowercased()
        return mime.hasPrefix(kind == .video ? "video/" : "image/")
    }
}

// MARK: - Toolkit differences

/// Where the two Android toolkits differ for the media bubbles — one flag per difference, as
/// ``ImageViewerGestures/Behavior`` does. `.swiftUI` is Compose, `.uiKit` the Kotlin toolkit.
public struct MediaBubbleBehavior: Hashable, Sendable {
    /// The metadata list's size from which the legacy bubbles take it (``MessageMedia/legacyAttachments(_:)``).
    public let legacyMetadataMinimum: Int
    /// A playable tile of the video grid plays in the system player, that video only, and "+N"
    /// plays the first video (KICR `:366-383`); otherwise the in-app video viewer pages through
    /// the message (ICR `:884-885`).
    public let gridVideoPlaysInSystemPlayer: Bool
    /// A tile of the legacy multi-image grid opens anything. Kotlin never sets the grid's click
    /// listeners (android-bugs.md L71; KICR `:345-349`, `imagebubble/CometChatImageBubble.kt:581-583`).
    public let legacyGridTileOpens: Bool
    /// The legacy video viewer keeps attachments with an empty URL, so pages stay parallel to
    /// the tiles. Kotlin drops them before opening at the tapped index (L72;
    /// `videobubble/CometChatVideoBubble.kt:898-915`).
    public let legacyVideoKeepsEmptyURLs: Bool
    /// A viewer opens only when some attachment has a URL (ICR `:730-732`, `:758-760`); Kotlin
    /// opens for any non-empty list (KICR `:1349`).
    public let opensOnlyWithSomeURL: Bool

    public static let swiftUI = MediaBubbleBehavior(legacyMetadataMinimum: 1, gridVideoPlaysInSystemPlayer: false,
                                                    legacyGridTileOpens: true, legacyVideoKeepsEmptyURLs: true,
                                                    opensOnlyWithSomeURL: true)
    public static let uiKit = MediaBubbleBehavior(legacyMetadataMinimum: 2, gridVideoPlaysInSystemPlayer: true,
                                                  legacyGridTileOpens: false, legacyVideoKeepsEmptyURLs: false,
                                                  opensOnlyWithSomeURL: false)
}

// MARK: - Grid layout

/// The media grid's arrangement for a count — Compose's `MediaGrid` branches (MABU `:321-475`),
/// drawn at v5's measurements (`GalleryGridView`, `CometChatMultiAttachmentBubbles.swift:217-288`).
package enum MediaGridLayout: Hashable, Sendable {
    /// One tile, the full width.
    case single
    /// Two tiles side by side.
    case pair
    /// Three tiles, the lead tall on the leading side and two stacked beside it — the lead is
    /// portrait.
    case threeTall
    /// Three tiles, the lead wide on top and two below — the lead is landscape, square, still
    /// loading, broken or unreadable.
    case threeWide
    /// Four tiles, 2 × 2; `overflow` more hide behind "+N" on the fourth.
    case quad(overflow: Int)

    /// At most four tiles show (MABU `:90`).
    public static let maxVisible = 4

    /// The layout for `count` attachments, `nil` for none. `leadIsPortrait` matters for three
    /// only: `true` picks ``threeTall``; `false` or `nil` — still loading — ``threeWide``, as
    /// Compose does until the lead settles (`portrait == true`, MABU `:369-373`).
    public static func select(count: Int, leadIsPortrait: Bool?) -> MediaGridLayout? {
        switch count {
        case ..<1: nil
        case 1: .single
        case 2: .pair
        case 3: leadIsPortrait == true ? .threeTall : .threeWide
        default: .quad(overflow: count - maxVisible)
        }
    }

    public var visibleCount: Int {
        switch self {
        case .single: 1
        case .pair: 2
        case .threeTall, .threeWide: 3
        case .quad: 4
        }
    }

    /// "+N" on the fourth tile: every attachment beyond four (MABU `:323`, `:453`).
    public var overflowCount: Int {
        if case .quad(let overflow) = self { return max(overflow, 0) }
        return 0
    }

    /// The fourth tile's text — Android's literal `"+$overflowCount"` (MABU `:543`), in every locale.
    public static func overflowLabel(_ count: Int) -> String { "+" + String(count) }

    /// Portrait is taller than wide, strictly (MABU `:592`, `:598`); a square lead is not.
    /// `nil` when the size is unknown.
    public static func isPortrait(width: Double, height: Double) -> Bool? {
        guard width > 0, height > 0 else { return nil }
        return height > width
    }

    /// Where the three-tile grid reads its lead's orientation — Compose's
    /// `rememberFirstMediaPortrait(firstTileThumbnailUrl ?: fileUrl, isVideo)` (MABU `:370-371`,
    /// `:580-606`): the thumbnail when the message has one, else the file; decoded as a **video
    /// frame** in a video grid. A video grid with a thumbnail therefore asks the video decoder for
    /// an image, which it cannot decode, and always lays out wide (android-bugs.md L131). `nil`
    /// for a broken lead, which skips the detection (`:369`).
    public static func leadOrientationSource(kind: MediaBubbleKind, lead: ChatAttachment,
                                             thumbnailURL: URL?) -> (url: URL, asVideo: Bool)? {
        guard lead.matches(kind), let url = thumbnailURL ?? lead.url else { return nil }
        return (url, kind == .video)
    }
}

/// The legacy bubbles' grid, with `enableMultipleAttachments` off — Compose's `ImageGrid` /
/// `VideoGrid` (`CometChatImageBubble.kt:392-526`, `CometChatVideoBubble.kt:446-594`): square
/// tiles, two per row.
package enum LegacyMediaLayout: Hashable, Sendable {
    /// No attachment yet — an upload in flight: one empty tile that does nothing (`:135-145`).
    case empty
    case single
    case pair
    /// Two on top, one below beside an empty cell.
    case twoOverOne
    /// 2 × 2, `overflow` more behind "+N" on the fourth.
    case quad(overflow: Int)

    public static func select(count: Int) -> LegacyMediaLayout {
        switch count {
        case ..<1: .empty
        case 1: .single
        case 2: .pair
        case 3: .twoOverOne
        default: .quad(overflow: count - MediaGridLayout.maxVisible)
        }
    }

    public var overflowCount: Int {
        if case .quad(let overflow) = self { return max(overflow, 0) }
        return 0
    }
}

// MARK: - Duration

/// A video tile's duration pill text — Compose's `formatDurationMs` (`CometChatAudioBubble.kt:266-270`):
/// whole seconds, truncated, as `mm:ss` with the minutes unbounded. `nil` when the length is
/// unknown or not positive, which hides the pill (`MultiAttachmentBubbleUtils.kt:709`).
public enum MediaDurationLabel {
    public static func text(seconds: Double?) -> String? {
        guard let seconds, seconds.isFinite, seconds > 0 else { return nil }
        let total = Int((seconds * 1000).rounded(.down)) / 1000
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

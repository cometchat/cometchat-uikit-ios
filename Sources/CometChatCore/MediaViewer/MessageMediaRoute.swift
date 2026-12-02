import Foundation

// What a tap on an image or video bubble opens — imageviewer.md §2's caller matrix for the
// list's media bubbles, per toolkit. The pure bubble only raises `onMediaClick(index,
// attachment)`; the connected SwiftUI list and the UIKit cell turn it into a presentation with
// this, so the two toolkits' routes are decided once, in Core.
//
// SwiftUI is Compose's `InternalContentRenderer` (ICR `:716-770`, `:827-899`); UIKit the Kotlin
// renderer (KICR `:319-395`, `:1348-1359`) and its legacy bubbles.

/// Where a media tap goes.
public enum MessageMediaRoute: Sendable {
    /// The in-app image viewer.
    case imageViewer(MediaViewerRequest)
    /// The in-app video viewer.
    case videoViewer(MediaViewerRequest)
    /// The platform's player, that video alone — Android's `ACTION_VIEW` hand-off.
    case systemPlayer(url: String, mimeType: String)
    /// Nothing opens.
    case none

    /// What a tap opens.
    ///
    /// - Parameters:
    ///   - attachments: the list the bubble draws — the grid's ``MessageMedia/resolvedAttachments``
    ///     or, with `legacy`, ``MessageMedia/legacyAttachments(_:)``.
    ///   - index: the tapped tile.
    ///   - overflow: the tap landed on the "+N" tile.
    ///   - legacy: `enableMultipleAttachments` is off (bubbles.md B3).
    public static func forTap(kind: MediaBubbleKind, attachments: [ChatAttachment], index: Int,
                              overflow: Bool = false, legacy: Bool,
                              behavior: MediaBubbleBehavior) -> MessageMediaRoute {
        guard attachments.indices.contains(index) else { return .none }
        if legacy {
            return legacyRoute(kind: kind, attachments: attachments, index: index, overflow: overflow,
                               behavior: behavior)
        }
        let start = overflow ? 0 : index
        switch kind {
        case .image:
            // Every attachment, the broken ones as no-preview pages, from the tapped tile —
            // "+N" from the first (ICR `:848-849`; KICR `:338-343`).
            return open(attachments, at: start, video: false, behavior)
        case .video:
            guard behavior.gridVideoPlaysInSystemPlayer else {
                return open(attachments, at: start, video: true, behavior)          // ICR `:884-885`
            }
            // Kotlin: a playable tile plays alone; a broken one opens the image viewer on itself;
            // "+N" plays the first video (KICR `:372-383`).
            if overflow {
                guard let first = attachments.first(where: { $0.matches(.video) }) else { return .none }
                return .systemPlayer(url: first.url?.absoluteString ?? "", mimeType: first.mimeType)
            }
            let tapped = attachments[index]
            if tapped.matches(.video) {
                return .systemPlayer(url: tapped.url?.absoluteString ?? "", mimeType: tapped.mimeType)
            }
            return open([tapped], at: 0, video: false, behavior)
        }
    }

    /// With `enableMultipleAttachments` off.
    private static func legacyRoute(kind: MediaBubbleKind, attachments: [ChatAttachment], index: Int,
                                    overflow: Bool, behavior: MediaBubbleBehavior) -> MessageMediaRoute {
        // Neither toolkit's renderer gives the legacy grid an `onMoreClick`, so "+N" opens
        // nothing (android-bugs.md L130; ICR `:854-861`, `:890-898`; KB
        // `imagebubble/CometChatImageBubble.kt:622-624`, `videobubble/CometChatVideoBubble.kt:762-764`).
        if overflow { return .none }
        let isGrid = attachments.count > 1
        switch kind {
        case .image:
            if behavior.legacyGridTileOpens {
                // Compose: the tapped image alone (ICR `:859`, `:716-719`).
                return open([attachments[index]], at: 0, video: false, behavior)
            }
            // Kotlin: the single image opens its list from page 0; a grid tile opens nothing (L71;
            // `imagebubble/CometChatImageBubble.kt:160-166`, `:800-811`).
            return isGrid ? .none : open(attachments, at: 0, video: false, behavior)
        case .video:
            if behavior.legacyVideoKeepsEmptyURLs {
                // Compose: the tapped video alone (ICR `:895-896`, `:744-747`).
                return open([attachments[index]], at: 0, video: true, behavior)
            }
            // Kotlin: the attachments with a URL, opened at the tapped tile's index — which shifts
            // after a dropped one (L72; `videobubble/CometChatVideoBubble.kt:891-920`). Its MIME
            // falls back to `video/*` only when the SDK's is null, which `ChatAttachment` cannot
            // be, so an empty MIME stays empty.
            let playable = attachments.filter { ($0.url?.absoluteString ?? "").isEmpty == false }
            guard !playable.isEmpty else { return .none }
            let request = MediaViewerRequest(urls: playable.map { $0.url?.absoluteString ?? "" },
                                             fileNames: playable.map(\.fileName),
                                             mimeTypes: playable.map(\.mimeType),
                                             startIndex: min(max(index, 0), playable.count - 1))
            return .videoViewer(request)
        }
    }

    /// The four parallel lists, empty URLs kept (ICR `:730-741`, `:758-769`): the video viewer
    /// takes `video/*` for an empty MIME (`:766`), the image viewer each MIME as it is (L69).
    private static func open(_ attachments: [ChatAttachment], at start: Int, video: Bool,
                             _ behavior: MediaBubbleBehavior) -> MessageMediaRoute {
        let urls = attachments.map { $0.url?.absoluteString ?? "" }
        if attachments.isEmpty || (behavior.opensOnlyWithSomeURL && urls.allSatisfy(\.isEmpty)) { return .none }
        let request = MediaViewerRequest(
            urls: urls, fileNames: attachments.map(\.fileName),
            mimeTypes: attachments.map { video && $0.mimeType.isEmpty ? "video/*" : $0.mimeType },
            startIndex: min(max(start, 0), attachments.count - 1))
        return video ? .videoViewer(request) : .imageViewer(request)
    }

    /// The request, for either viewer.
    public var request: MediaViewerRequest? {
        switch self {
        case .imageViewer(let r), .videoViewer(let r): r
        case .systemPlayer, .none: nil
        }
    }
}

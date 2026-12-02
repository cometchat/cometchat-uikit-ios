import Foundation

// The image and video viewers' input — Android's intent extras as a value
// (imageviewer.md §3.1).
//
// Android keys, at `ff3d94b42`: CIA/CVA = Compose `imageviewer/ui/CometChat{Image,Video}ViewerActivity.kt`,
// CIS/CVS = the Compose screens, KIA/KVA = Kotlin `shared/mediaviewer/CometChat{Image,Video}ViewerActivity.kt`.

/// Which of Android's two viewers a request opens. Both take the same four extras
/// (CIA:145-151, CVA:139-145; KIA:40-43, KVA:35-38), so one request serves both.
public enum MediaViewerKind: String, Sendable, CaseIterable {
    case image
    case video
}

/// What a full-screen media viewer shows: parallel lists of URL, file name and MIME,
/// and the page to open at.
///
/// Strings, not `URL`s: an **empty** entry is meaningful, because it keeps the lists
/// parallel — page *i* is the message's tile *i* (imageviewer.md §2).
///
/// ```swift
/// @State private var viewer: MediaViewerRequest?
/// …
/// viewer = MediaViewerRequest(urls: urls, fileNames: names, mimeTypes: mimes, startIndex: 2)
/// …
/// .cometChatImageViewer(request: $viewer)
/// ```
public struct MediaViewerRequest: Identifiable, Hashable, Sendable {

    /// Fresh per request, so presenting the same attachments twice presents twice.
    public let id: UUID
    /// The media URLs, in tile order. Android `EXTRA_IMAGE_URLS` / `ARGS_IMAGE_URLS`.
    public var urls: [String]
    /// File names parallel to `urls` — used by download and share.
    public var fileNames: [String]
    /// MIME types parallel to `urls` — decide the no-preview page and the share type.
    public var mimeTypes: [String]
    /// The page to open at. Clamped when read (`startPage`).
    public var startIndex: Int

    /// Android's list `createIntent` (CIA:179-192; KIA:57-70; KVA:64-77).
    public init(urls: [String], fileNames: [String], mimeTypes: [String], startIndex: Int = 0) {
        self.id = UUID()
        self.urls = urls
        self.fileNames = fileNames
        self.mimeTypes = mimeTypes
        self.startIndex = startIndex
    }

    /// Android's single-item `createIntent` (CIA:162-167, CVA:156-161, KVA:45-50).
    public init(url: String, fileName: String, mimeType: String) {
        self.init(urls: [url], fileNames: [fileName], mimeTypes: [mimeType], startIndex: 0)
    }

    /// `startIndex` clamped to `0…count − 1` (CIS:55-57; KIA:103-104; KVA:107-108).
    package var startPage: Int { MediaViewerRules.clampedPage(startIndex, count: urls.count) }

    /// Page *i*'s URL, file name and MIME — each `""` when its list is short.
    package func page(_ index: Int) -> MediaViewerPage {
        MediaViewerRules.page(index, urls: urls, fileNames: fileNames, mimeTypes: mimeTypes)
    }
}

/// One page's data, as the viewers read it.
public struct MediaViewerPage: Hashable, Sendable {
    public var url: String
    public var fileName: String
    public var mimeType: String

    public init(url: String, fileName: String, mimeType: String) {
        self.url = url; self.fileName = fileName; self.mimeType = mimeType
    }
}

/// The page rules both toolkits share. Each is one Android expression.
package enum MediaViewerRules {

    /// Clamped to `0…count − 1`; `0` for an empty list (Kotlin's `coerceAtLeast(0)`,
    /// KIA:104; Compose never reaches it, CIS:51).
    package static func clampedPage(_ index: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return min(max(index, 0), count - 1)
    }

    /// Compose's `getOrElse(page) { "" }` (CIS:75, 81-82). Kotlin indexes directly and
    /// would crash on short lists (KIA:145-146); no Kit caller passes them, so the
    /// lookup serves both.
    package static func page(_ index: Int, urls: [String], fileNames: [String],
                             mimeTypes: [String]) -> MediaViewerPage {
        func at(_ list: [String]) -> String { list.indices.contains(index) ? list[index] : "" }
        return MediaViewerPage(url: at(urls), fileName: at(fileNames), mimeType: at(mimeTypes))
    }

    /// Whether a page shows "No preview available" instead of the media.
    ///
    /// The MIME, lowercased, is non-empty and does not start with `image/` (image
    /// viewer, both toolkits: CIS:75-76, KIA:216-217) or `video/` (the **Compose**
    /// video viewer only, CVS:79-80 — the Kotlin one tries to play anything). **An
    /// empty MIME tries the preview.**
    package static func showsNoPreview(mimeType: String, in viewer: MediaViewerKind) -> Bool {
        let mime = mimeType.lowercased()
        guard !mime.isEmpty else { return false }
        switch viewer {
        case .image: return !mime.hasPrefix("image/")
        case .video: return !mime.hasPrefix("video/")
        }
    }
}

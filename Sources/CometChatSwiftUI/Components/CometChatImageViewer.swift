import SwiftUI
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// **The connected image viewer** — Compose's `CometChatImageViewerActivity` (CIA): the
/// pure `CometChatUI.CometChatImageViewer` with the activity's defaults.
///
/// ```swift
/// .fullScreenCover(item: $request) { r in
///     CometChatImageViewer(imageUrls: r.urls, fileNames: r.fileNames, mimeTypes: r.mimeTypes,
///                          initialPage: r.startIndex)
/// }
/// ```
///
/// Or let the Kit present it: `.cometChatImageViewer(request: $request)`.
///
/// Every parameter of the pure screen is here. `onBack`, `onDownload` and `onShare` are
/// optional: `nil` does what the activity does — close; save to `Documents/` and toast
/// "Downloading"; download and open the share sheet.
public struct CometChatImageViewer: View {

    private let imageUrls: [String]
    private let fileNames: [String]
    private let mimeTypes: [String]
    private let initialPage: Int
    package let style: CometChatImageViewerStyle
    private let onBack: (() -> Void)?
    private let onDownload: ((_ url: String, _ fileName: String, _ mimeType: String) -> Void)?
    private let onShare: ((_ url: String, _ fileName: String, _ mimeType: String) -> Void)?
    private let imageSource: any ImageSource

    @State private var actions: MediaViewerActions
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cometChatMediaViewerClose) private var close

    /// - Parameters:
    ///   - imageSource: defaults to the Kit's shared cached loader, which also reads the
    ///     `file://` URL of a composer's staged copy.
    public init(imageUrls: [String], fileNames: [String], mimeTypes: [String],
                initialPage: Int = 0,
                style: CometChatImageViewerStyle = CometChatImageViewerStyle(),
                onBack: (() -> Void)? = nil,
                onDownload: ((_ url: String, _ fileName: String, _ mimeType: String) -> Void)? = nil,
                onShare: ((_ url: String, _ fileName: String, _ mimeType: String) -> Void)? = nil,
                imageSource: any ImageSource = CometChatSharedImageSource()) {
        self.init(imageUrls: imageUrls, fileNames: fileNames, mimeTypes: mimeTypes,
                  initialPage: initialPage, style: style, onBack: onBack, onDownload: onDownload,
                  onShare: onShare, imageSource: imageSource, actions: MediaViewerActions())
    }

    /// One image — Android's single-item `createIntent` (CIA:162-167).
    public init(imageUrl: String, fileName: String, mimeType: String,
                style: CometChatImageViewerStyle = CometChatImageViewerStyle(),
                onBack: (() -> Void)? = nil,
                onDownload: ((_ url: String, _ fileName: String, _ mimeType: String) -> Void)? = nil,
                onShare: ((_ url: String, _ fileName: String, _ mimeType: String) -> Void)? = nil,
                imageSource: any ImageSource = CometChatSharedImageSource()) {
        self.init(imageUrls: [imageUrl], fileNames: [fileName], mimeTypes: [mimeType],
                  style: style, onBack: onBack, onDownload: onDownload, onShare: onShare,
                  imageSource: imageSource)
    }

    /// Tests: inject the actions (and through them the downloader).
    package init(imageUrls: [String], fileNames: [String], mimeTypes: [String],
                 initialPage: Int, style: CometChatImageViewerStyle,
                 onBack: (() -> Void)?,
                 onDownload: ((String, String, String) -> Void)?,
                 onShare: ((String, String, String) -> Void)?,
                 imageSource: any ImageSource, actions: MediaViewerActions) {
        self.imageUrls = imageUrls
        self.fileNames = fileNames
        self.mimeTypes = mimeTypes
        self.initialPage = initialPage
        self.style = style
        self.onBack = onBack
        self.onDownload = onDownload
        self.onShare = onShare
        self.imageSource = imageSource
        _actions = State(wrappedValue: actions)
    }

    public var body: some View {
        CometChatUI.CometChatImageViewer(
            imageUrls: imageUrls, fileNames: fileNames, mimeTypes: mimeTypes,
            initialPage: initialPage, style: style,
            onBack: onBack ?? { (close ?? { dismiss() })() },
            onDownload: onDownload ?? { url, name, _ in actions.download(url: url, fileName: name) },
            onShare: onShare ?? { url, name, mime in actions.share(url: url, fileName: name, mimeType: mime) })
        .cometChatImageSource(imageSource)
        .cometChatToast($actions.toast)
        .cometChatShare(item: $actions.shareItem, source: \.source) { item in
            ShareSheet(items: [item.url]).presentationDetents([.medium, .large])
        }
    }
}

/// **The connected video viewer** — Compose's `CometChatVideoViewerActivity` (CVA).
///
/// As ``CometChatImageViewer``; players come from `videoSurface`, by default an
/// `AVPlayer` per page.
public struct CometChatVideoViewer: View {

    private let videoUrls: [String]
    private let fileNames: [String]
    private let mimeTypes: [String]
    private let initialPage: Int
    package let style: CometChatImageViewerStyle
    private let onBack: (() -> Void)?
    private let onDownload: ((_ url: String, _ fileName: String, _ mimeType: String) -> Void)?
    private let onShare: ((_ url: String, _ fileName: String, _ mimeType: String) -> Void)?
    private let videoSurface: any VideoSurface

    @State private var actions: MediaViewerActions
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cometChatMediaViewerClose) private var close

    public init(videoUrls: [String], fileNames: [String], mimeTypes: [String],
                initialPage: Int = 0,
                style: CometChatImageViewerStyle = CometChatImageViewerStyle(),
                onBack: (() -> Void)? = nil,
                onDownload: ((_ url: String, _ fileName: String, _ mimeType: String) -> Void)? = nil,
                onShare: ((_ url: String, _ fileName: String, _ mimeType: String) -> Void)? = nil,
                videoSurface: any VideoSurface = CometChatAVPlayerSurface()) {
        self.init(videoUrls: videoUrls, fileNames: fileNames, mimeTypes: mimeTypes,
                  initialPage: initialPage, style: style, onBack: onBack, onDownload: onDownload,
                  onShare: onShare, videoSurface: videoSurface, actions: MediaViewerActions())
    }

    /// One video — Android's single-item `createIntent` (CVA:156-161).
    public init(videoUrl: String, fileName: String, mimeType: String,
                style: CometChatImageViewerStyle = CometChatImageViewerStyle(),
                onBack: (() -> Void)? = nil,
                onDownload: ((_ url: String, _ fileName: String, _ mimeType: String) -> Void)? = nil,
                onShare: ((_ url: String, _ fileName: String, _ mimeType: String) -> Void)? = nil,
                videoSurface: any VideoSurface = CometChatAVPlayerSurface()) {
        self.init(videoUrls: [videoUrl], fileNames: [fileName], mimeTypes: [mimeType],
                  style: style, onBack: onBack, onDownload: onDownload, onShare: onShare,
                  videoSurface: videoSurface)
    }

    package init(videoUrls: [String], fileNames: [String], mimeTypes: [String],
                 initialPage: Int, style: CometChatImageViewerStyle,
                 onBack: (() -> Void)?,
                 onDownload: ((String, String, String) -> Void)?,
                 onShare: ((String, String, String) -> Void)?,
                 videoSurface: any VideoSurface, actions: MediaViewerActions) {
        self.videoUrls = videoUrls
        self.fileNames = fileNames
        self.mimeTypes = mimeTypes
        self.initialPage = initialPage
        self.style = style
        self.onBack = onBack
        self.onDownload = onDownload
        self.onShare = onShare
        self.videoSurface = videoSurface
        _actions = State(wrappedValue: actions)
    }

    public var body: some View {
        CometChatUI.CometChatVideoViewer(
            videoUrls: videoUrls, fileNames: fileNames, mimeTypes: mimeTypes,
            initialPage: initialPage, style: style,
            onBack: onBack ?? { (close ?? { dismiss() })() },
            onDownload: onDownload ?? { url, name, _ in actions.download(url: url, fileName: name) },
            onShare: onShare ?? { url, name, mime in actions.share(url: url, fileName: name, mimeType: mime) })
        .cometChatVideoSurface(videoSurface)
        .cometChatToast($actions.toast)
        .cometChatShare(item: $actions.shareItem, source: \.source) { item in
            ShareSheet(items: [item.url]).presentationDetents([.medium, .large])
        }
    }
}

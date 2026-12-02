import SwiftUI
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

// Android's `createIntent` + `startActivity` (imageviewer.md §4.1): present a viewer for a
// request. The activities are translucent (`themes.xml:9-13`), so the cover's background
// is clear and the drag-to-dismiss fade shows the chat beneath; they open without the
// cover's slide and close with a 150 ms fade (`cometchat_fade_out_fast`, CIA:138-142).
// No callbacks and no style — the activity takes neither (L63).

extension View {
    /// Presents the image viewer while `request` is non-`nil`; clears it on close.
    public func cometChatImageViewer(request: Binding<MediaViewerRequest?>) -> some View {
        modifier(MediaViewerCover(request: request, kind: .image))
    }

    /// Presents the video viewer while `request` is non-`nil`; clears it on close.
    public func cometChatVideoViewer(request: Binding<MediaViewerRequest?>) -> some View {
        modifier(MediaViewerCover(request: request, kind: .video))
    }
}

/// What the presentation forces and builds.
package enum MediaViewerPresentation {
    /// The viewer is always dark, in a light app and a dark one: its page is black, so the
    /// bar's glass and the no-preview colours take the dark scheme (L62, ENG-57717). The
    /// theme is still the default one — the app's theme does not reach the viewer (L62).
    package static let colorScheme: ColorScheme = .dark
    package static let theme = CometChatTheme()
    /// The cross-dissolve in, and Android's fast fade out.
    package static let fadeIn: TimeInterval = 0.3
    package static let fadeOut: TimeInterval = 0.15

    /// The viewer the Kit opens for `request` — defaults only (L63).
    @MainActor package static func imageViewer(for request: MediaViewerRequest) -> CometChatImageViewer {
        CometChatImageViewer(imageUrls: request.urls, fileNames: request.fileNames,
                             mimeTypes: request.mimeTypes, initialPage: request.startIndex)
    }

    @MainActor package static func videoViewer(for request: MediaViewerRequest) -> CometChatVideoViewer {
        CometChatVideoViewer(videoUrls: request.urls, fileNames: request.fileNames,
                             mimeTypes: request.mimeTypes, initialPage: request.startIndex)
    }
}

/// The forced appearance, as a modifier so a test can host it.
///
/// The environment's scheme is what the viewer's own views draw with; the preferred scheme
/// carries it to the cover's presentation, so what the viewer presents — the "Can't play"
/// alert, the share sheet — is dark too, as in UIKit's viewer (`overrideUserInterfaceStyle`,
/// ENG-57722). A preferred scheme stops at the nearest presentation: the app keeps its own.
package struct MediaViewerAppearance: ViewModifier {
    package init() {}
    package func body(content: Content) -> some View {
        content
            .cometChatTheme(MediaViewerPresentation.theme)
            .environment(\.colorScheme, MediaViewerPresentation.colorScheme)
            .preferredColorScheme(MediaViewerPresentation.colorScheme)
    }
}

struct MediaViewerCover: ViewModifier {
    @Binding var request: MediaViewerRequest?
    let kind: MediaViewerKind
    @State private var presented: MediaViewerRequest?

    func body(content: Content) -> some View {
        content
            .onAppear { sync(request) }
            .onChange(of: request) { _, new in sync(new) }
            .fullScreenCover(item: $presented, onDismiss: { request = nil }) { r in
                FadingCover(kind: kind, request: r) { request = nil }
                    .presentationBackground(.clear)
            }
    }

    /// Presents without the cover's own slide. Closing needs none either: by then the
    /// content has faded out, so the cover's slide down carries nothing visible.
    private func sync(_ new: MediaViewerRequest?) {
        guard presented?.id != new?.id else { return }
        guard new != nil else { presented = nil; return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { presented = new }
    }
}

/// The cover's content: fades in, fades out, then asks to close.
private struct FadingCover: View {
    let kind: MediaViewerKind
    let request: MediaViewerRequest
    let onClosed: () -> Void
    @State private var opacity: Double = 0

    var body: some View {
        viewer
            .modifier(MediaViewerAppearance())
            .environment(\.cometChatMediaViewerClose, close)
            .opacity(opacity)
            .onAppear {
                withAnimation(.easeInOut(duration: MediaViewerPresentation.fadeIn)) { opacity = 1 }
            }
    }

    @ViewBuilder private var viewer: some View {
        switch kind {
        case .image: MediaViewerPresentation.imageViewer(for: request)
        case .video: MediaViewerPresentation.videoViewer(for: request)
        }
    }

    private func close() {
        withAnimation(.easeOut(duration: MediaViewerPresentation.fadeOut)) { opacity = 0 }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(MediaViewerPresentation.fadeOut))
            onClosed()
        }
    }
}

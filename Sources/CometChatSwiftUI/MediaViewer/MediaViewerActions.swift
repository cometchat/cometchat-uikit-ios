import SwiftUI
import UIKit
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// What Compose's viewer activities do when the screen calls back — download with a
/// "Downloading" toast, share through the share sheet (CIA:52-136, CVA:51-130).
///
/// Neither reports failure: the toast shows as soon as the download is queued, before it
/// can fail, and a failed share shows nothing (L73).
@MainActor
@Observable
package final class MediaViewerActions {

    package var toast: CometChatToastMessage?
    package var shareItem: SharedFile?
    /// Toasts shown so far — L73's evidence.
    package private(set) var toastCount = 0

    @ObservationIgnored package let downloader: MediaDownloader
    /// The last download or share in flight, so a test can wait for it.
    @ObservationIgnored package private(set) var lastTask: Task<Void, Never>?

    package init(downloader: MediaDownloader = MediaDownloader(behavior: .swiftUI)) {
        self.downloader = downloader
    }

    /// `downloadImage(url, name)` — the MIME is not used (CIA:53, CVA:52).
    package func download(url: String, fileName: String) {
        guard let task = downloader.download(url: url, fileName: fileName) else { return }
        toast = CometChatToastMessage(CometChatStrings.downloading)
        toastCount += 1
        lastTask = Task { _ = await task.value }
    }

    /// `shareImage` / `shareVideo`: validate, reuse or fetch, then the share sheet.
    package func share(url: String, fileName: String, mimeType: String) {
        let downloader = self.downloader
        lastTask = Task { [weak self] in
            guard let file = await downloader.fileToShare(url: url, fileName: fileName, mimeType: mimeType) else { return }
            self?.shareItem = SharedFile(url: file, source: CometChatShareSource.mediaViewer)
        }
    }
}

/// A file handed to the share sheet.
package struct SharedFile: Identifiable, Hashable {
    package let id = UUID()
    package let url: URL
    /// The source view the share sheet's popover hangs on, on a regular width (`cometChatShare`).
    package var source: String?

    package init(url: URL, source: String? = nil) {
        self.url = url
        self.source = source
    }
}

/// `UIActivityViewController` — the platform's share sheet, Android's chooser.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

extension EnvironmentValues {
    /// Set by the presentation modifiers: closes the cover with its fade. `nil` outside one.
    @Entry var cometChatMediaViewerClose: (@MainActor () -> Void)? = nil
}

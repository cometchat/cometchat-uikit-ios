import Foundation

// Download and share for the media viewers — what Android's activities do
// (imageviewer.md §3.3). Foundation only.
//
// Android: Compose `CometChatImageViewerActivity.kt:63-136` and
// `CometChatVideoViewerActivity.kt:62-130`; Kotlin `MediaUtils.kt:522-537` (download)
// and `:582-662` (share).
//
// Where files go. Android saves to the public Downloads directory, which has no iOS
// counterpart; the Kit saves to the app's `Documents/`, where the file bubble saves
// too. Share looks there first — **a file of the same name is shared as it is, without
// downloading** (L67).

/// Fetches a remote file to a temporary location. The seam tests replace, so no test
/// touches the network.
package protocol MediaFetching: Sendable {
    /// The downloaded file and the HTTP status code.
    func fetch(_ url: URL) async throws -> (file: URL, statusCode: Int)
}

/// `URLSession.download(from:)`.
package struct URLSessionMediaFetcher: MediaFetching {
    package init() {}
    package func fetch(_ url: URL) async throws -> (file: URL, statusCode: Int) {
        let (file, response) = try await URLSession.shared.download(from: url)
        return (file, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }
}

/// Saves and shares a viewer's current page, as Android's viewer activities do.
///
/// Neither reports failure to the user — no error, no toast (L73). Failures are
/// logged through ``CometChatLog``.
public struct MediaDownloader: Sendable {

    /// Where Compose's and Kotlin's download and share differ.
    public struct Behavior: Hashable, Sendable {
        /// An empty file name: Compose falls back to the URL's last path component, then
        /// `"download"` (CIA:69); Kotlin passes it on and nothing is saved (KMU:529-532).
        public var fallsBackForEmptyFileName: Bool
        /// Compose shares only when URL, file name and MIME are all non-empty (CIU:109-111,
        /// CVA:87); the Kotlin image viewer checks only that its lists are non-empty
        /// (KIA:152). L69.
        public var shareRequiresAllFields: Bool

        /// Compose's activities — the SwiftUI toolkit.
        public static let swiftUI = Behavior(fallsBackForEmptyFileName: true, shareRequiresAllFields: true)
        /// Kotlin's activities — the UIKit toolkit.
        public static let uiKit = Behavior(fallsBackForEmptyFileName: false, shareRequiresAllFields: false)
    }

    public let behavior: Behavior
    /// `Documents/` unless a test supplies another.
    package let directory: URL
    package let fetcher: any MediaFetching

    public init(behavior: Behavior) {
        self.init(behavior: behavior, directory: Self.documentsDirectory, fetcher: URLSessionMediaFetcher())
    }

    package init(behavior: Behavior, directory: URL, fetcher: any MediaFetching) {
        self.behavior = behavior
        self.directory = directory
        self.fetcher = fetcher
    }

    /// The app's `Documents/` — the Kit's download folder.
    public static var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    // MARK: - Download

    /// Android's `DownloadManager.enqueue`: saves `url` to `Documents/` under `fileName`,
    /// with a unique suffix when the name is taken.
    ///
    /// Returns the queued download, or `nil` when it is refused — the URL is empty or
    /// not `http` / `https` (`DownloadManager` refuses anything else, so a composer's
    /// local file saves nothing, L68), or the name is empty under `.uiKit`. Compose
    /// toasts "Downloading" as soon as this returns non-`nil`, before the download can
    /// fail (L73). The task's value is the saved file, `nil` on any failure.
    @discardableResult
    public func download(url: String, fileName: String) -> Task<URL?, Never>? {
        guard !url.isEmpty else {
            CometChatLog.emit(.warning, .data, "media download refused: empty url")
            return nil
        }
        guard let remote = URL(string: url), Self.isHTTP(remote) else {
            CometChatLog.emit(.warning, .data, "media download refused: not an http(s) url")
            return nil
        }
        guard let name = resolvedDownloadName(fileName, url: remote) else {
            CometChatLog.emit(.warning, .data, "media download refused: empty file name")
            return nil
        }
        let directory = self.directory, fetcher = self.fetcher
        return Task.detached(priority: .utility) {
            do {
                let (temp, status) = try await fetcher.fetch(remote)
                defer { try? FileManager.default.removeItem(at: temp) }
                // DownloadManager fails a download on an HTTP error; nothing is kept.
                guard (200..<300).contains(status) else {
                    CometChatLog.emit(.warning, .data, "media download failed", [.errorCode("http_\(status)")])
                    return nil
                }
                let destination = Self.uniqueDestination(for: name, in: directory)
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: temp, to: destination)
                CometChatLog.emit(.info, .data, "media downloaded")
                return destination
            } catch {
                CometChatLog.emit(.warning, .data, "media download failed", [.errorCode(String(describing: type(of: error)))])
                return nil
            }
        }
    }

    /// The name the download saves under, or `nil` when there is none. Only the name's last path
    /// component is used (``sanitizedFileName(_:)``).
    package func resolvedDownloadName(_ fileName: String, url: URL) -> String? {
        if let name = Self.sanitizedFileName(fileName) { return name }
        guard behavior.fallsBackForEmptyFileName else { return nil }
        // Compose: `url.substringAfterLast('/').ifEmpty { "download" }`.
        let last = url.absoluteString.split(separator: "/", omittingEmptySubsequences: false).last.map(String.init) ?? ""
        return Self.sanitizedFileName(last) ?? "download"
    }

    /// A sender-supplied file name as a file name, never a path: its last path component, with
    /// `/` and `\` both separators; `nil` when that is empty, `.` or `..`. A name such as
    /// `../Library/x.bin` would otherwise be saved or shared outside the directory
    /// (uikit-ios#1483 F14).
    package static func sanitizedFileName(_ name: String) -> String? {
        let last = name.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? ""
        let trimmed = last.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed == "." || trimmed == ".." ? nil : trimmed
    }

    /// `name`, or `name-1.ext`, `name-2.ext`… — `DownloadManager`'s rule for a taken name.
    package static func uniqueDestination(for name: String, in directory: URL) -> URL {
        let first = directory.appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: first.path) else { return first }
        let ext = (name as NSString).pathExtension
        let base = ext.isEmpty ? name : String(name.dropLast(ext.count + 1))
        var n = 1
        while true {
            let candidate = directory.appendingPathComponent(ext.isEmpty ? "\(base)-\(n)" : "\(base)-\(n).\(ext)")
            if !FileManager.default.fileExists(atPath: candidate.path) { return candidate }
            n += 1
        }
    }

    // MARK: - Share

    /// Android's download-then-share: the file to hand to the share sheet, or `nil` when
    /// nothing is shared.
    ///
    /// 1. `.swiftUI` needs a non-empty URL, name and MIME (L69).
    /// 2. `Documents/<fileName>` — **if it exists, it is shared as it is** (L67).
    /// 3. Otherwise the URL is fetched; anything but HTTP 200 stops it, and so does a URL
    ///    that is not `http(s)` (L68). The file is written and returned — it stays in
    ///    `Documents/`, as Android's stays in Downloads.
    public func fileToShare(url: String, fileName: String, mimeType: String) async -> URL? {
        if behavior.shareRequiresAllFields,
           !ImageViewerGestures.isShareValid(url: url, fileName: fileName, mimeType: mimeType) {
            CometChatLog.emit(.warning, .data, "media share refused: url, name or mime empty")
            return nil
        }
        // Kotlin would resolve an empty name to the Downloads directory itself, which
        // exists, and share the directory. The Kit shares nothing instead: handing the
        // app's whole Documents folder to the share sheet is not a copy worth making.
        guard let name = Self.sanitizedFileName(fileName) else {
            CometChatLog.emit(.warning, .data, "media share refused: empty file name")
            return nil
        }
        let file = directory.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: file.path) { return file }

        guard let remote = URL(string: url), Self.isHTTP(remote) else {
            CometChatLog.emit(.warning, .data, "media share failed: not an http(s) url")
            return nil
        }
        do {
            let (temp, status) = try await fetcher.fetch(remote)
            defer { try? FileManager.default.removeItem(at: temp) }
            guard status == 200 else {
                CometChatLog.emit(.warning, .data, "media share failed", [.errorCode("http_\(status)")])
                return nil
            }
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: temp, to: file)
            return file
        } catch {
            CometChatLog.emit(.warning, .data, "media share failed", [.errorCode(String(describing: type(of: error)))])
            return nil
        }
    }

    private static func isHTTP(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()
        return (scheme == "http" || scheme == "https") && url.host != nil
    }
}

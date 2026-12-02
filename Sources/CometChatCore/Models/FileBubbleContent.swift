import Foundation

// The file bubble's rules as values (bubbles.md §4.5, B3; message-list/bubble-file). Behaviour is
// Android v6's at ff3d94b42 — Compose's `CometChatFilesBubble.kt` (the 1…N stack, the default),
// `CometChatFileBubble.kt` (the legacy bubble, `enableMultipleAttachments` off),
// `utils/FileTypeUtils.kt` (the size line) and `InternalContentRenderer.kt` (ICR: which file a
// tap opens and which a download fetches). The look is v5's and lives in the views.

// MARK: - Toolkit differences

/// Where the two Android toolkits differ for the file bubble. `.swiftUI` is Compose, `.uiKit`
/// the Kotlin toolkit.
public struct FileBubbleBehavior: Hashable, Sendable {
    /// A tapped card opens that card's file (Kotlin binds each card to its attachment,
    /// `filesbubble/CometChatFilesBubble.kt:200`, `:308-311`). Compose's renderer ignores the
    /// index and opens the message's single attachment, whatever was tapped (ICR `:967`, `:977`,
    /// `openFileAttachment` `:519-568`; android-bugs.md L10).
    public let opensTappedFile: Bool

    public static let swiftUI = FileBubbleBehavior(opensTappedFile: false)
    public static let uiKit = FileBubbleBehavior(opensTappedFile: true)
}

// MARK: - Content

/// What a file message's bubble draws and what its taps reach — decided from the message and
/// the list's `enableMultipleAttachments`, as Compose's renderer decides (ICR `:946-984`).
public struct FileBubbleContent: Equatable, Sendable {

    /// Which of Compose's two file bubbles draws the message.
    public enum Layout: Hashable, Sendable {
        /// `CometChatFilesBubble` — `enableMultipleAttachments` on, the default: every attachment
        /// as a card, more than three collapsing behind a toggle, the caption under them.
        case files
        /// `CometChatFileBubble` — `enableMultipleAttachments` off: Android's legacy bubble, a
        /// row per file, "Download All" under two or more, no caption (B3; android-bugs.md L139).
        case legacy
    }

    /// Cards shown before the "+N more" toggle (`COLLAPSED_FILE_COUNT`, `CometChatFilesBubble.kt:45`).
    public static let collapsedCount = 3

    public let layout: Layout
    /// The files the bubble draws, in order.
    ///
    /// - `.files`: the SDK's list, else the metadata list, else the single attachment —
    ///   `resolveAttachments` (`MultiAttachmentBubbleUtils.kt:117-121`), every attachment whatever
    ///   its MIME (`CometChatFilesBubble.kt:77-79`). Empty draws nothing (`:80`).
    /// - `.legacy`: **never the SDK's list** — the metadata list when non-empty, else the single
    ///   attachment (`extractFileAttachments`, `CometChatFileBubble.kt:356-366`; B3). Empty draws
    ///   one "Unknown file" row with no download icon (`:147-160`).
    public let files: [ChatAttachment]
    /// The per-card download icon — Compose's `shouldShowDownloadIcon`: the message's single
    /// attachment has a URL. One answer for every card (ICR `:501-507`, `:954-956`; L138).
    public let showsDownloadIcon: Bool
    /// The caption under the cards — `.files` only, when the text is not empty (Compose
    /// `MultiAttachmentCaption`'s `isNullOrEmpty`, `MultiAttachmentBubbleUtils.kt:741`). The legacy
    /// bubble takes no caption (L139).
    public let caption: String?
    /// What a download index resolves against — `getAttachmentsList` (ICR `:683-714`): the SDK's
    /// list, else the metadata list, else the single attachment, in **both** layouts (L136).
    let downloadable: [ChatAttachment]
    /// `MediaMessage.getAttachment()` — what a tap opens on the SwiftUI side (L10).
    let primary: ChatAttachment?

    /// - Parameters:
    ///   - message: A file message. Without ``ChatMessage/media`` (fixtures) its ``ChatMessage/attachments``
    ///     stand in for the SDK's list and the first of them for the single attachment.
    ///   - enableMultipleAttachments: The list's flag (Compose `LocalEnableMultipleAttachments`,
    ///     `MultiAttachmentBubbleUtils.kt:98`), default `true`.
    public init(_ message: ChatMessage, enableMultipleAttachments: Bool = true) {
        let single = message.media?.attachment ?? (message.media == nil ? message.attachments.first : nil)
        let resolved = message.media?.resolvedAttachments ?? message.attachments
        primary = single
        downloadable = resolved
        showsDownloadIcon = !(single?.url?.absoluteString.isEmpty ?? true)
        if enableMultipleAttachments {
            layout = .files
            files = resolved
            caption = (message.text?.isEmpty ?? true) ? nil : message.text
        } else {
            layout = .legacy
            // Compose's rule, the legacy media bubbles' too (`MessageMedia.legacyAttachments(.swiftUI)`).
            files = message.media?.legacyAttachments(.swiftUI) ?? (single.map { [$0] } ?? [])
            caption = nil
        }
    }

    /// The legacy bubble's "Download All" — two or more files (`showDownloadAllButton = attachments.size > 1`,
    /// `CometChatFileBubble.kt:109`). The default layout has none.
    public var showsDownloadAll: Bool { layout == .legacy && files.count > 1 }

    /// Whether the cards collapse behind the toggle — `.files` with more than three.
    public var canCollapse: Bool { layout == .files && files.count > Self.collapsedCount }

    /// Cards drawn: all when expanded or at most three, else three (`CometChatFilesBubble.kt:83-85`).
    public func visibleCount(expanded: Bool) -> Int {
        canCollapse && !expanded ? Self.collapsedCount : files.count
    }

    /// The toggle's "+N" — the cards the collapsed stack hides.
    public var hiddenCount: Int { max(0, files.count - Self.collapsedCount) }

    // MARK: Taps

    /// The file a tap on card `index` opens, or `nil` when nothing opens.
    ///
    /// `.swiftUI`: the message's single attachment, whatever was tapped, and only with a URL
    /// (ICR `openFileAttachment` `:552-554`; L10). `.uiKit`: the tapped card's file.
    public func fileToOpen(tapped index: Int, behavior: FileBubbleBehavior) -> ChatAttachment? {
        if behavior.opensTappedFile { return files.indices.contains(index) ? files[index] : nil }
        guard let primary, let url = primary.url, !url.absoluteString.isEmpty else { return nil }
        return primary
    }

    /// The download card `index`'s icon starts — `downloadFileAttachment` (ICR `:583-593`):
    /// entry `index` of the **downloadable** list, which is not the drawn one in the legacy
    /// layout (L136); nothing without a URL. An empty name becomes `file_<epoch ms>`.
    public func download(at index: Int, now: Date = Date()) -> FileDownload? {
        guard downloadable.indices.contains(index),
              let url = downloadable[index].url?.absoluteString, !url.isEmpty else { return nil }
        let name = downloadable[index].fileName
        return FileDownload(url: url, fileName: name.isEmpty ? "file_\(Self.millis(now))" : name)
    }

    /// What "Download All" starts — `downloadAllFileAttachments` (ICR `:601-616`): every entry of
    /// the downloadable list with a URL (L136), an empty name becoming `file_<epoch ms>_<index>`,
    /// and each name reserved against the ones before it, so two same-named files never share a
    /// destination (`:603-607`). A taken name takes `MediaDownloader`'s `name-1.ext` suffix, the
    /// Kit's rule for a name taken on disk.
    public func downloadAll(now: Date = Date()) -> [FileDownload] {
        var reserved = Set<String>()
        return downloadable.enumerated().compactMap { index, attachment in
            guard let url = attachment.url?.absoluteString, !url.isEmpty else { return nil }
            let base = attachment.fileName.isEmpty ? "file_\(Self.millis(now))_\(index)" : attachment.fileName
            return FileDownload(url: url, fileName: Self.reserve(base, in: &reserved))
        }
    }

    private static func millis(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded(.down)) }

    /// `name`, or `name-1.ext`, `name-2.ext`… — the first not in `reserved`, which then holds it.
    static func reserve(_ name: String, in reserved: inout Set<String>) -> String {
        var candidate = name
        if reserved.contains(candidate) {
            let ext = (name as NSString).pathExtension
            let base = ext.isEmpty ? name : String(name.dropLast(ext.count + 1))
            var n = 1
            repeat {
                candidate = ext.isEmpty ? "\(base)-\(n)" : "\(base)-\(n).\(ext)"
                n += 1
            } while reserved.contains(candidate)
        }
        reserved.insert(candidate)
        return candidate
    }

    // MARK: Text

    /// A card's second line, "1.5 MB • PDF" — Compose's `formatFileSubtitle` (`FileTypeUtils.kt:143-151`):
    /// the size, then the extension **of the name** (not `fileExtension`), or the size alone.
    public static func subtitle(size: Int, fileName: String?, locale: Locale = .current) -> String {
        let sizeText = formatSize(size, locale: locale)
        let ext = fileExtension(fileName)
        return ext.isEmpty ? sizeText : "\(sizeText) • \(ext)"
    }

    /// Compose's `formatFileSize` (`FileTypeUtils.kt:101-114`): `"0 B"` for zero or less (an
    /// unknown size reads "0 B" too); otherwise 1024-based units, a whole number bare ("1 KB"),
    /// anything else to one decimal in the device's locale ("1.5 MB", "1,5 MB") — Java's
    /// `String.format("%.1f")`, which rounds the value's shortest decimal form half-up. The unit
    /// names are Compose's, English in every locale.
    public static func formatSize(_ bytes: Int, locale: Locale = .current) -> String {
        guard bytes > 0 else { return "0 B" }
        let units = ["B", "KB", "MB", "GB", "TB"]
        let groups = Int(log10(Double(bytes)) / log10(1024.0))       // `.toInt()` truncates
        let index = min(max(groups, 0), units.count - 1)
        let size = Double(bytes) / pow(1024.0, Double(index))
        if size == size.rounded(.towardZero) { return "\(Int64(size)) \(units[index])" }
        return "\(oneDecimal(size, locale: locale)) \(units[index])"
    }

    /// Java's `%.1f`: the shortest decimal that reads back as `value` (`Double.toString`),
    /// rounded half-up to one place, in `locale`'s digits and separator, no grouping.
    static func oneDecimal(_ value: Double, locale: Locale) -> String {
        var exact = Decimal(string: "\(value)", locale: Locale(identifier: "en_US_POSIX")) ?? Decimal(value)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &exact, 1, .plain)
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 1
        formatter.maximumFractionDigits = 1
        return formatter.string(from: rounded as NSDecimalNumber) ?? "\(rounded)"
    }

    /// Compose's `getFileExtension` (`FileTypeUtils.kt:122-134`): after the last dot, cut at a
    /// `?`, upper-cased; empty for a blank name, no dot, or a trailing dot.
    public static func fileExtension(_ fileName: String?) -> String {
        guard let fileName, !fileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let dot = fileName.lastIndex(of: "."), fileName.index(after: dot) != fileName.endIndex
        else { return "" }
        let ext = fileName[fileName.index(after: dot)...]
        let clean = ext.firstIndex(of: "?").map { ext[..<$0] } ?? ext
        return clean.uppercased()
    }
}

/// A file to save — handed to `MediaDownloader.download(url:fileName:)` by the connected layer.
public struct FileDownload: Hashable, Sendable {
    public let url: String
    public let fileName: String

    public init(url: String, fileName: String) {
        self.url = url
        self.fileName = fileName
    }
}

import SwiftUI
import CometChatCore

// The file-type glyph, shared by the composer's attachment tile and the message list's file
// bubble (bubbles.md §4.5) — one classifier, one set of art. Behaviour is Compose's
// `FileType` / `getFileType` (`shared/messagebubble/utils/FileTypeUtils.kt:10-71` at ff3d94b42)
// with its matchers (`UIKitConstants.FileTypeMatchers`, chatuikit-core `UIKitConstants.kt:358-389`);
// the art is v5's designed per-type vectors (`GalleryFileType.iconAssetName`,
// `CometChatMultiAttachmentBubbles.swift:875-895`), imported as `cc-file-type-*`.

/// Compose's `FileType`: what a file is, by MIME **or** extension, the first match winning in
/// the order pdf · doc · xls · ppt · zip · audio · video · image · text · link · unknown.
enum FileType: Equatable, Sendable, CaseIterable {
    case pdf, doc, xls, ppt, zip, audio, video, image, text, link, unknown

    /// Compose's `getFileType(mimeType, fileUrl)` (`FileTypeUtils.kt:31-71`): per type, the
    /// lowercased MIME contains a keyword (documents) or starts with a prefix (media), **or** the
    /// lowercased URL ends with one of the type's extensions. A URL that matches no extension but
    /// starts with `http://` or `https://` is a **link** — so a sent file of any unmatched type,
    /// whose URL is always remote, draws the link glyph, and `unknown` needs a file with no URL
    /// (android-bugs.md L135).
    init(mimeType: String?, fileUrl: String?) {
        let mime = mimeType?.lowercased() ?? ""
        let url = fileUrl?.lowercased() ?? ""
        func mimeContainsAny(_ k: [String]) -> Bool { k.contains { !mime.isEmpty && mime.contains($0) } }
        func urlEndsWithAny(_ e: [String]) -> Bool { e.contains { url.hasSuffix($0) } }
        if mime.contains("pdf") || urlEndsWithAny([".pdf"]) { self = .pdf }
        else if mimeContainsAny(["msword", "wordprocessingml"]) || urlEndsWithAny([".doc", ".docx"]) { self = .doc }
        else if mimeContainsAny(["spreadsheet", "excel"]) || urlEndsWithAny([".xls", ".xlsx", ".csv"]) { self = .xls }
        else if mimeContainsAny(["presentation", "powerpoint"]) || urlEndsWithAny([".ppt", ".pptx"]) { self = .ppt }
        else if mimeContainsAny(["zip", "compressed", "archive", "rar", "7z", "tar", "gzip"])
                    || urlEndsWithAny([".zip", ".rar", ".7z", ".tar", ".gz"]) { self = .zip }
        else if mime.hasPrefix("audio/") || urlEndsWithAny([".mp3", ".wav", ".aac", ".m4a", ".ogg", ".flac"]) { self = .audio }
        else if mime.hasPrefix("video/") || urlEndsWithAny([".mp4", ".mov", ".avi", ".mkv", ".webm"]) { self = .video }
        else if mime.hasPrefix("image/")
                    || urlEndsWithAny([".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp", ".svg"]) { self = .image }
        else if mime.hasPrefix("text/")
                    || urlEndsWithAny([".txt", ".rtf", ".md", ".json", ".xml", ".html", ".css", ".js"]) { self = .text }
        else if ["http://", "https://"].contains(where: { url.hasPrefix($0) }) { self = .link }   // LINK_PREFIXES
        else { self = .unknown }
    }

    /// The composer's call: the tile passes the file **name** as Compose's `fileUrl`
    /// (`CometChatAttachmentTile.kt:330`).
    init(mimeType: String?, name: String?) {
        self.init(mimeType: mimeType, fileUrl: name)
    }

    /// Compose's enum name — what `cometchat_a11y_file_type` reads aloud ("File type: PDF").
    var androidName: String {
        switch self {
        case .pdf: "PDF"
        case .doc: "DOC"
        case .xls: "XLS"
        case .ppt: "PPT"
        case .zip: "ZIP"
        case .audio: "AUDIO"
        case .video: "VIDEO"
        case .image: "IMAGE"
        case .text: "TEXT"
        case .link: "LINK"
        case .unknown: "UNKNOWN"
        }
    }
}

/// The file-type glyph — v5's designed per-type vector (`GalleryFileType.iconAssetName`,
/// MAB:875-895), in its own colours, fitted in its box (appearance spec 14.10).
struct FileTypeGlyph: View {
    let type: FileType

    /// The type's asset — v5's `file-type-<kind>`.
    static func asset(_ type: FileType) -> CometChatAsset {
        switch type {
        case .pdf: .fileTypePdf
        case .doc: .fileTypeWord
        case .xls: .fileTypeXlsx
        case .ppt: .fileTypePpt
        case .zip: .fileTypeZip
        case .audio: .fileTypeAudio
        case .video: .fileTypeVideo
        case .image: .fileTypeImage
        case .text: .fileTypeText
        case .link: .fileTypeLink
        case .unknown: .fileTypeGeneric
        }
    }

    /// The type's image, as the glyph draws it.
    static func image(_ type: FileType) -> Image { Image(asset(type)) }

    var body: some View {
        Self.image(type)
            .renderingMode(.original)
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
    }
}

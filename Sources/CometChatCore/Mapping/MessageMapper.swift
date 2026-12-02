import Foundation
import CometChatSDK

/// Message-to-display mapping shared by the Kit's message surfaces.
///
/// These two helpers are Android's shared preview building blocks, used by the quoted
/// message in a bubble and by the composer's reply and edit previews:
/// `mediaPreviewSubtitle` (compose `CometChatMessagePreview.kt:266`) and
/// `buildReplyPreviewAnnotatedString` (compose `MarkdownPreviewUtils.kt`).
///
/// They follow Android's **Compose** toolkit, which the SwiftUI toolkit copies. The Kotlin
/// View toolkit renders captions through `ConversationSubtitleRenderer` instead — every
/// list item, newline-joined, code and links styled — and the UIKit toolkit ports that on
/// its own side.
///
/// Formats come back as ``RichTextFormatsAttribute`` runs; Core has no fonts or colours,
/// so each toolkit styles them (Android applies the subtitle colour over the whole text).
/// `package`, not `public`: the connected bubble and the satellites in the other modules map one
/// SDK message through ``bubbleMessage(_:currentUserUID:formatters:mentionAllID:toolkit:)``, as the
/// list does; nothing here is integrator API.
package enum MessageMapper {

    /// A one-line subtitle for a media message: more than one attachment reads
    /// "N Images · caption" (or "N Images"); one attachment reads its caption if it has
    /// one, else its file name, else the message type.
    static func mediaPreviewSubtitle(_ message: MediaMessage) -> AttributedString {
        let attachmentCount = resolveAttachments(message).count
        let caption = message.caption.flatMap { isBlank($0) ? nil : $0 }
        if attachmentCount > 1 {
            let countLabel = mediaCountLabel(androidType(message), attachmentCount)
            guard let caption else { return AttributedString(countLabel) }
            var result = AttributedString(countLabel + " · ")
            result.append(flattenMarkdownForPreview(MarkdownRenderer.parse(caption)))
            return result
        }
        if let caption { return flattenMarkdownForPreview(MarkdownRenderer.parse(caption)) }
        return AttributedString(message.attachment?.fileName ?? androidType(message))
    }

    /// Markdown reduced to one preview line — Android's `buildReplyPreviewAnnotatedString`.
    ///
    /// Only the first bullet item and the first ordered item survive; segments join with a
    /// space; list items keep their "• " / "N. " prefix; a code block is plain text. Inline
    /// markers are stripped, and only bold, italic, underline and strikethrough are kept —
    /// inline code and links become plain text.
    static func flattenMarkdownForPreview(_ segments: [MarkdownRenderer.RenderedSegment]) -> AttributedString {
        var seenBullet = false
        var seenOrdered = false
        let filtered = segments.filter { segment in
            switch segment {
            case .bulletItem:
                if seenBullet { return false }
                seenBullet = true
                return true
            case .orderedItem:
                if seenOrdered { return false }
                seenOrdered = true
                return true
            default:
                return true
            }
        }

        var result = AttributedString()
        var isFirst = true
        for segment in filtered {
            if !isFirst { result.append(AttributedString(" ")) }
            isFirst = false

            let raw: String
            let prefix: String
            switch segment {
            case .codeBlock(let code, _):
                // Code blocks: plain text, no formatting at all.
                result.append(AttributedString(code))
                continue
            case .text(let text, _), .blockquote(let text, _):
                raw = text; prefix = ""
            case .bulletItem(let text, _):
                raw = text; prefix = "• "
            case .orderedItem(let number, let text, _):
                raw = text; prefix = "\(number). "
            }

            let (plain, spans) = MarkdownRenderer.parseInline(raw)
            var piece = AttributedString(prefix + plain)
            let offset = (prefix as NSString).length
            let limit = offset + (plain as NSString).length
            for span in spans where keptFormats.contains(span.format) {
                // Android's `coerceAtMost` to the segment's end. Offsets are UTF-16.
                let start = min(offset + span.start, limit)
                let end = min(offset + span.end, limit)
                guard start < end,
                      let range = Range(NSRange(location: start, length: end - start), in: piece)
                else { continue }
                for run in piece[range].runs {
                    var formats = run[RichTextFormatsAttribute.self] ?? []
                    formats.insert(span.format)
                    piece[run.range][RichTextFormatsAttribute.self] = formats
                }
            }
            result.append(piece)
        }
        return result
    }

    /// Android's `resolveAttachments`: the message's attachment list, else the list in its
    /// metadata, else its single attachment.
    static func resolveAttachments(_ message: MediaMessage) -> [Attachment] {
        if let list = message.attachments, !list.isEmpty { return list }
        if let fromMetadata = attachmentsFromMetadata(message) { return fromMetadata }
        return message.attachment.map { [$0] } ?? []
    }

    // MARK: -

    /// Android reads `message.type`, a string; the iOS SDK has the `messageType` enum.
    private static func androidType(_ message: MediaMessage) -> String {
        switch message.messageType {
        case .image: "image"
        case .video: "video"
        case .audio: "audio"
        case .file: "file"
        default: ""
        }
    }

    /// The formats a preview keeps (Android `:94`); code and links are left plain.
    private static let keptFormats: Set<RichTextFormat> = [.bold, .italic, .underline, .strikethrough]

    private static func mediaCountLabel(_ type: String?, _ count: Int) -> String {
        let format: String
        switch type?.lowercased() {
        case "image": format = CometChatCoreStrings.imagesCount
        case "video": format = CometChatCoreStrings.videosCount
        case "audio": format = CometChatCoreStrings.audioCount
        default: format = CometChatCoreStrings.filesCount
        }
        return String(format: format, count)
    }

    /// Android `resolveAttachmentsFromMetadata`: `metadata.attachments`, each entry's
    /// `url`, `fileName`, `extension`, `mimeType`; nil when absent, empty or malformed.
    private static func attachmentsFromMetadata(_ message: MediaMessage) -> [Attachment]? {
        guard let entries = message.metaData?["attachments"] as? [[String: Any]] else { return nil }
        let result = entries.map { json in
            Attachment(fileName: json["fileName"] as? String ?? "",
                       fileExtension: json["extension"] as? String ?? "",
                       fileMimeType: json["mimeType"] as? String ?? "",
                       fileUrl: json["url"] as? String ?? "")
        }
        return result.isEmpty ? nil : result
    }

    private static func isBlank(_ s: String) -> Bool {
        s.unicodeScalars.allSatisfy { CharacterSet.whitespacesAndNewlines.contains($0) }
    }
}

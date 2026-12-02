import Foundation
import CometChatSDK

/// The composer's text decisions — its edit and reply previews (CometChatCore.md §4.1).
///
/// Ports of Compose's `DefaultReplyPreview.kt:78-143` and `DefaultEditPreview.kt:62-99`,
/// each separately, as on Android. **They serve the SwiftUI toolkit**: the View toolkit
/// builds its previews differently (KT:4650-4757), and the UIKit toolkit ports those on its
/// own side. Both are built on MessageList's two preview helpers,
/// ``MessageMapper/mediaPreviewSubtitle(_:)`` and
/// ``MessageMapper/flattenMarkdownForPreview(_:)``; the bubble quote stays MessageList's.
///
/// The text comes back as formatted runs — ``RichTextFormatsAttribute`` and the formatters'
/// own attributes — which each toolkit styles; nothing here is a colour or a font.
@MainActor
public enum ComposerMapper {

    /// The reply preview (`DefaultReplyPreview.kt:78-143`): the sender's name, or "You" for
    /// the logged-in user's message, and the message's content:
    ///
    /// * a text message: "This message was deleted" when deleted — **text messages only**,
    ///   so a deleted media or custom message shows its old content (#42); otherwise the
    ///   formatters' preview spans, the markdown reduced to one line, and the formatters'
    ///   runs laid back over it;
    /// * a media message: the attachment summary, or "Photo" / "Video" / "Audio" /
    ///   "Document" when that is empty;
    /// * a custom message: a label per type, else its conversation text, else its type;
    /// * a card: its text, else "Card Message";
    /// * anything else: its type.
    public static func replyPreview(for message: BaseMessage,
                                    formatters: [any CometChatTextFormatter]) -> ComposerMessagePreview {
        replyPreview(for: message, formatters: formatters, loggedInUID: CometChat.getLoggedInUser()?.uid)
    }

    /// The edit preview (`DefaultEditPreview.kt:62-99`): "Edit", and a media message's
    /// attachment summary — with **no** fallback label — or a text message's text through
    /// the same three steps as the reply's. Deleted, custom and card messages are not
    /// handled: they preview as empty text.
    public static func editPreview(for message: BaseMessage,
                                   formatters: [any CometChatTextFormatter]) -> ComposerMessagePreview {
        if let media = message as? MediaMessage {
            return ComposerMessagePreview(title: CometChatCoreStrings.edit,
                                          text: MessageMapper.mediaPreviewSubtitle(media),
                                          mediaKind: mediaKind(media))
        }
        let rawText = (message as? TextMessage)?.text ?? ""
        return ComposerMessagePreview(title: CometChatCoreStrings.edit,
                                      text: formattedText(rawText, message: message, formatters: formatters))
    }

    /// `replyPreview(for:formatters:)` with the logged-in user given — for tests.
    static func replyPreview(for message: BaseMessage, formatters: [any CometChatTextFormatter],
                             loggedInUID: String?) -> ComposerMessagePreview {
        // Kotlin compares two nullable uids, so no sender and no session also reads "You".
        let title = message.sender?.uid == loggedInUID ? CometChatCoreStrings.youTitle : (message.sender?.name ?? "")
        return ComposerMessagePreview(title: title, text: replyText(message, formatters: formatters),
                                      mediaKind: (message as? MediaMessage).flatMap(mediaKind),
                                      typeGlyph: replyGlyph(message))
    }

    /// v5's glyph before the reply's text (`CometChatMessagePreview.swift:160-192`,
    /// origin/master-v5): deleted for any deleted message; a link for a text message holding
    /// a URL; the media kinds; and the sticker, poll, whiteboard, document and meeting
    /// custom types. Appearance only — the text follows Compose's rules above.
    static func replyGlyph(_ message: BaseMessage) -> ComposerMessagePreview.TypeGlyph? {
        if message.deletedAt > 0 { return .deleted }
        if let text = message as? TextMessage { return containsURL(text.text) ? .link : nil }
        if let media = message as? MediaMessage { return mediaKind(media).map(ComposerMessagePreview.TypeGlyph.init) }
        if let custom = message as? CustomMessage {
            return switch custom.type {
            case "extension_sticker": .sticker
            case "extension_poll": .poll
            case "extension_whiteboard": .collaborativeWhiteboard
            case "extension_document": .collaborativeDocument
            case "meeting": .meeting
            default: nil
            }
        }
        return nil
    }

    /// v5's `RichTextFormatterManager.containsURLs`: the data detector finds a link.
    private static func containsURL(_ text: String) -> Bool {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return false
        }
        return detector.firstMatch(in: text, options: [], range: NSRange(location: 0, length: text.utf16.count)) != nil
    }

    // MARK: - Content

    private static func replyText(_ message: BaseMessage, formatters: [any CometChatTextFormatter]) -> AttributedString {
        if let text = message as? TextMessage {
            if text.deletedAt > 0 { return AttributedString(CometChatCoreStrings.thisMessageDeleted) }
            return formattedText(text.text, message: message, formatters: formatters)
        }
        if let media = message as? MediaMessage {
            let summary = MessageMapper.mediaPreviewSubtitle(media)
            if !summary.characters.isEmpty { return summary }
            let label: String = switch media.messageType {
            case .image: CometChatCoreStrings.messageImage
            case .video: CometChatCoreStrings.messageVideo
            case .audio: CometChatCoreStrings.messageAudio
            case .file: CometChatCoreStrings.messageDocument
            default: typeName(media)
            }
            return AttributedString(label)
        }
        if let custom = message as? CustomMessage {
            let label: String = switch custom.type {
            case "extension_poll": CometChatCoreStrings.poll
            case "extension_sticker": CometChatCoreStrings.messageSticker
            case "location": CometChatCoreStrings.messageLocation
            case "extension_document": CometChatCoreStrings.messageDocument
            case "extension_whiteboard": CometChatCoreStrings.collaborativeWhiteboard
            case "meeting": CometChatCoreStrings.meeting
            default: custom.conversationText ?? custom.type ?? ""
            }
            return AttributedString(label)
        }
        if let card = message as? CardMessage {
            let text = card.text.flatMap { $0.isEmpty ? nil : $0 }
            return AttributedString(text ?? CometChatCoreStrings.messageCard)
        }
        return AttributedString(typeName(message))
    }

    /// The three steps both previews run on text (`DefaultReplyPreview.kt:92-111`): the
    /// formatters' preview spans; the markdown reduced to one line, keeping bold, italic,
    /// underline and strikethrough; then the formatters' runs laid back over the result at
    /// the same UTF-16 offsets, clamped — offsets that markdown markers have shifted land
    /// where they land, as on Android.
    static func formattedText(_ rawText: String, message: BaseMessage,
                              formatters: [any CometChatTextFormatter]) -> AttributedString {
        if rawText.isEmpty { return AttributedString(rawText) }
        var result = AttributedString(rawText)
        for formatter in formatters {
            result = formatter.preparePreviewSpan(message, result)
        }
        var styled = MessageMapper.flattenMarkdownForPreview(MarkdownRenderer.parse(String(result.characters)))
        let length = String(styled.characters).utf16.count
        for run in result.runs where run.attributes != AttributeContainer() {
            let span = NSRange(run.range, in: result)
            let start = min(max(span.location, 0), length)
            let end = min(max(span.location + span.length, start), length)
            guard start < end,
                  let range = Range(NSRange(location: start, length: end - start), in: styled) else { continue }
            styled[range].mergeAttributes(run.attributes)
        }
        return styled
    }

    private static func mediaKind(_ message: MediaMessage) -> ComposerMessagePreview.MediaKind? {
        switch message.messageType {
        case .image: .image
        case .video: .video
        case .audio: .audio
        case .file: .file
        default: nil
        }
    }

    /// Android's `message.type` string; the iOS SDK's type is an enum.
    private static func typeName(_ message: BaseMessage) -> String {
        if let custom = message as? CustomMessage { return custom.type ?? "" }
        return switch message.messageType {
        case .text: "text"
        case .image: "image"
        case .video: "video"
        case .audio: "audio"
        case .file: "file"
        case .custom: "custom"
        case .groupMember: "groupMember"
        case .assistant: "assistant"
        case .toolResult: "tool-result"
        case .toolArguments: "tool-arguments"
        case .card: "card"
        @unknown default: ""
        }
    }
}

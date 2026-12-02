import UIKit
import CometChatSDK
import CometChatCore

// The View toolkit's own edit and reply previews (KT:4650-4757) — ported here rather than
// taken from Core's `ComposerMapper`, which ports Compose's (CometChatCore.md §4.1): the
// edit preview renders markdown through `ConversationSubtitleRenderer` and media through
// `MultiAttachmentUtils.mediaPreviewSubtitle`; the reply preview's title is "You" for the
// user's own message and its text runs the formatters with **no** markdown rendered.

extension CometChatMessageComposer {

    // MARK: - Edit preview (KT:4650-4684)

    func updateEditPreview(_ message: BaseMessage?) {
        if let message, !hideEditPreviewValue {
            presentEditPreview(for: message)
        } else {
            hideEditPreview()
        }
        invalidateIntrinsicContentSize()
    }

    /// The default body of ``presentEditPreview(for:)``.
    func showEditPreview(_ message: BaseMessage) {
        editPreviewView.isHidden = false
        editPreviewView.title = CometChatStrings.composerEditMessage
        let font = editPreviewView.messageFont
        let text: NSAttributedString
        if let media = message as? MediaMessage {
            text = ComposerPreviewText.mediaPreviewSubtitle(media, font: font)
        } else {
            let raw = (message as? TextMessage)?.text ?? ""
            var formatted = AttributedString(raw)
            for formatter in textFormattersList { formatted = formatter.preparePreviewSpan(message, formatted) }
            let overlay = previewOverlay(formatted)
            text = ConversationSubtitleRenderer.render(String(formatted.characters), font: font, formatterSpans: overlay)
        }
        editPreviewView.message = text
    }

    // MARK: - Reply preview (KT:4691-4757)

    func updateMessagePreview(_ message: BaseMessage?) {
        guard let message, !hideMessagePreviewValue else {
            messagePreviewView.isHidden = true
            invalidateIntrinsicContentSize()
            return
        }
        messagePreviewView.isHidden = false
        let loggedIn = CometChat.getLoggedInUser()
        messagePreviewView.title = message.sender?.uid == loggedIn?.uid
            ? CometChatStrings.composerYou : (message.sender?.name ?? "")
        let font = messagePreviewView.messageFont
        let subtitle: NSAttributedString
        if let text = message as? TextMessage {
            if text.deletedAt > 0 {
                subtitle = NSAttributedString(string: CometChatStrings.composerThisMessageDeleted)
            } else {
                // The formatters' spans shown as they are — no markdown (android-bugs #43).
                var formatted = AttributedString(text.text)
                for formatter in textFormattersList { formatted = formatter.preparePreviewSpan(message, formatted) }
                subtitle = previewOverlay(formatted)
            }
        } else if let media = message as? MediaMessage {
            let summary = ComposerPreviewText.mediaPreviewSubtitle(media, font: font)
            if summary.length > 0 {
                subtitle = summary
            } else {
                let label: String = switch media.messageType {
                case .image: CometChatStrings.messageImage
                case .video: CometChatStrings.messageVideo
                case .audio: CometChatStrings.messageAudio
                case .file: CometChatStrings.messageDocument
                default: ComposerPreviewText.typeName(media)
                }
                subtitle = NSAttributedString(string: label)
            }
        } else if let custom = message as? CustomMessage {
            let label: String = switch custom.type {
            case "extension_poll": CometChatStrings.poll
            case "extension_sticker": CometChatStrings.composerMessageSticker
            case "location": CometChatStrings.composerMessageLocation
            case "extension_document": CometChatStrings.messageDocument
            case "extension_whiteboard": CometChatStrings.composerCollaborativeWhiteboard
            case "meeting": CometChatStrings.composerMeeting
            default: custom.conversationText ?? custom.type ?? ""
            }
            subtitle = NSAttributedString(string: label)
        } else if let card = message as? CardMessage {
            let text = card.text.flatMap { $0.isEmpty ? nil : $0 }
            subtitle = NSAttributedString(string: text ?? CometChatStrings.composerMessageCard)
        } else {
            subtitle = NSAttributedString(string: ComposerPreviewText.typeName(message))
        }
        messagePreviewView.message = subtitle
        messagePreviewView.typeIcon = Self.replyTypeIcon(message)
        invalidateIntrinsicContentSize()
    }

    /// v5's reply-preview glyph for `message` (CMP:117-192; spec 12.15): the deleted mark for a
    /// deleted message; a link for text holding a URL; the media and extension glyphs; none
    /// otherwise.
    static func replyTypeIcon(_ message: BaseMessage) -> UIImage? {
        if message.deletedAt > 0 { return CometChatAsset.messageDeleted.uiImage }
        switch message.messageType {
        case .text:
            guard let text = (message as? TextMessage)?.text, containsURL(text) else { return nil }
            return UIImage(systemName: "link")
        case .image: return UIImage(systemName: "photo")
        case .video: return UIImage(systemName: "video")
        case .audio: return UIImage(systemName: "mic.fill")
        case .file: return UIImage(systemName: "doc.fill")
        case .custom:
            switch (message as? CustomMessage)?.type {
            case "extension_sticker": return CometChatAsset.stickerFilled.uiImage
            case "extension_poll": return CometChatAsset.poll.uiImage
            case "extension_whiteboard": return CometChatAsset.collaborativeWhiteboard.uiImage
            case "extension_document": return CometChatAsset.collaborativeDocument.uiImage
            case "meeting": return UIImage(systemName: "doc.fill")
            default: return nil
            }
        default:
            return nil
        }
    }

    /// Whether `text` holds a link — v5's `RichTextFormatterManager.containsURLs`, a data detector.
    static func containsURL(_ text: String) -> Bool {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return false
        }
        return detector.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)) != nil
    }

    /// A formatter's output as UIKit attributes — its own attributes, and a mention run's
    /// colours from ``mentionStyle`` (the style its slot names, background at 20 %).
    func previewOverlay(_ text: AttributedString) -> NSAttributedString {
        let converted = (try? NSAttributedString(text, including: \.uiKit)) ?? NSAttributedString(string: String(text.characters))
        let result = NSMutableAttributedString(attributedString: converted)
        var offset = 0
        for run in text.runs {
            let length = String(text[run.range].characters).utf16.count
            if run[CometChatMentionAttribute.self] != nil,
               let style = promptTextStyle(slot: run[CometChatMentionStyleSlotAttribute.self]) {
                let range = NSRange(location: offset, length: length)
                if let color = style.color { result.addAttribute(.foregroundColor, value: color, range: range) }
                if let bg = style.backgroundColor {
                    result.addAttribute(.backgroundColor, value: bg.withAlphaComponent(NonEditableSpan.backgroundAlpha),
                                        range: range)
                }
            }
            offset += length
        }
        return result
    }
}

// MARK: - The View toolkit's preview text

@MainActor
enum ComposerPreviewText {

    /// `MultiAttachmentUtils.mediaPreviewSubtitle` (`MultiAttachmentUtils.kt:236-252`): more
    /// than one attachment → "N Images · caption" / "N Images"; one → the caption, else the
    /// file name, else the type.
    static func mediaPreviewSubtitle(_ message: MediaMessage, font: UIFont) -> NSAttributedString {
        let count = resolveAttachments(message).count
        let caption = message.caption.flatMap { KotlinString.isBlank($0) ? nil : $0 }
        if count > 1 {
            let label = CometChatStrings.composerAttachmentCount(type: typeName(message), count: count)
            guard let caption else { return NSAttributedString(string: label) }
            let result = NSMutableAttributedString(string: label + " · ")
            result.append(ConversationSubtitleRenderer.render(caption, font: font))
            return result
        }
        if let caption { return ConversationSubtitleRenderer.render(caption, font: font) }
        return NSAttributedString(string: message.attachment?.fileName ?? typeName(message))
    }

    /// `resolveAttachments` (`MultiAttachmentUtils.kt:18-22`).
    static func resolveAttachments(_ message: MediaMessage) -> [Attachment] {
        if let list = message.attachments, !list.isEmpty { return list }
        if let raw = message.metaData?["attachments"] as? [[String: Any]], !raw.isEmpty {
            return raw.map { json in
                Attachment(fileName: json["fileName"] as? String ?? "",
                           fileExtension: json["extension"] as? String ?? "",
                           fileMimeType: json["mimeType"] as? String ?? "",
                           fileUrl: json["url"] as? String ?? "")
            }
        }
        return message.attachment.map { [$0] } ?? []
    }

    /// Android's `message.type` string; the iOS SDK's type is an enum.
    static func typeName(_ message: BaseMessage) -> String {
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

/// The View toolkit's `ConversationSubtitleRenderer` (`ConversationSubtitleRenderer.kt`, "CSR"):
/// markdown parsed into one flat string for a one-line preview — bullets as `• `, numbered
/// items as `N. `, quotes as `▎ ` in italics, code in monospace — with the formatters'
/// character styles laid back over their text.
@MainActor
enum ConversationSubtitleRenderer {

    /// `LeadingMarginSpan.Standard(16px)` — about 8 pt.
    static let blockIndent: CGFloat = 8

    static func render(_ markdown: String, font: UIFont, formatterSpans: NSAttributedString? = nil) -> NSAttributedString {
        if markdown.isEmpty { return NSAttributedString(string: "") }
        let segments = MarkdownRenderer.parse(markdown)
        let builder = NSMutableAttributedString()
        let source = markdown as NSString
        var searchFrom = 0
        func sourceStart(of raw: String) -> Int {
            let found = source.range(of: raw, options: [], range: NSRange(location: searchFrom, length: source.length - searchFrom))
            guard found.location != NSNotFound else { return -1 }
            searchFrom = found.location + found.length
            return found.location
        }
        for (index, segment) in segments.enumerated() {
            if index > 0 && builder.length > 0 { builder.append(NSAttributedString(string: "\n")) }
            switch segment {
            case let .text(text, _):
                appendText(builder, text, prefix: "", font: font, italic: false, indent: false,
                           formatterSpans, sourceStart(of: text))
            case let .codeBlock(code, _):
                let start = builder.length
                builder.append(NSAttributedString(string: code))
                builder.addAttribute(.font, value: monospace(font), range: NSRange(location: start, length: builder.length - start))
            case let .bulletItem(text, _):
                appendText(builder, text, prefix: "• ", font: font, italic: false, indent: true,
                           formatterSpans, sourceStart(of: text))
            case let .orderedItem(number, text, _):
                appendText(builder, text, prefix: "\(number). ", font: font, italic: false, indent: true,
                           formatterSpans, sourceStart(of: text))
            case let .blockquote(text, _):
                appendText(builder, text, prefix: "▎ ", font: font, italic: true, indent: true,
                           formatterSpans, sourceStart(of: text))
            }
        }
        return builder
    }

    private static func appendText(_ builder: NSMutableAttributedString, _ raw: String, prefix: String,
                                   font: UIFont, italic: Bool, indent: Bool,
                                   _ formatterSpans: NSAttributedString?, _ sourceStart: Int) {
        let (stripped, spans) = MarkdownRenderer.parseInline(raw)
        let start = builder.length
        builder.append(NSAttributedString(string: prefix + stripped))
        let whole = NSRange(location: start, length: builder.length - start)
        if indent {
            let p = NSMutableParagraphStyle()
            p.firstLineHeadIndent = blockIndent
            p.headIndent = blockIndent
            builder.addAttribute(.paragraphStyle, value: p, range: whole)
        }
        if italic { builder.addAttribute(.font, value: traits(font, .traitItalic), range: whole) }
        let segmentStart = start + (prefix as NSString).length
        for span in spans {
            let s = segmentStart + span.start, e = segmentStart + span.end
            guard s >= 0, e <= builder.length, s < e else { continue }
            let r = NSRange(location: s, length: e - s)
            switch span.format {
            case .bold: builder.addAttribute(.font, value: traits(currentFont(builder, s, font), .traitBold), range: r)
            case .italic: builder.addAttribute(.font, value: traits(currentFont(builder, s, font), .traitItalic), range: r)
            case .strikethrough: builder.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: r)
            case .underline, .link: builder.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: r)
            case .inlineCode, .codeBlock: builder.addAttribute(.font, value: monospace(font), range: r)
            case .bulletList, .orderedList, .blockquote: break
            }
        }
        applyFormatterSpans(builder, segmentStart, raw, stripped, formatterSpans, sourceStart)
    }

    /// CSR:129-185 — the formatter's styles mapped from the raw text onto the stripped one.
    private static func applyFormatterSpans(_ builder: NSMutableAttributedString, _ segmentStart: Int,
                                            _ raw: String, _ stripped: String,
                                            _ formatterSpans: NSAttributedString?, _ sourceStart: Int) {
        guard let formatterSpans, sourceStart >= 0 else { return }
        let original = Array(raw.utf16), plain = Array(stripped.utf16)
        var map = [Int](repeating: -1, count: original.count + 1)
        var si = 0, oi = 0
        while oi < original.count && si < plain.count {
            if original[oi] == plain[si] { map[oi] = si; si += 1 }
            oi += 1
        }
        map[original.count] = plain.count
        func mapPosition(_ pos: Int) -> Int {
            if pos < 0 { return 0 }
            if pos >= map.count { return plain.count }
            if map[pos] >= 0 { return map[pos] }
            var i = pos
            while i >= 0 { if map[i] >= 0 { return map[i] }; i -= 1 }
            return 0
        }
        let sourceEnd = sourceStart + original.count
        let limit = min(sourceEnd, formatterSpans.length)
        guard sourceStart < limit else { return }
        formatterSpans.enumerateAttributes(in: NSRange(location: sourceStart, length: limit - sourceStart)) { attrs, range, _ in
            let styles = attrs.filter { key, _ in
                key == .foregroundColor || key == .backgroundColor || key == .font || key == .underlineStyle
                    || key == .strikethroughStyle
            }
            guard !styles.isEmpty else { return }
            let relStart = max(range.location - sourceStart, 0)
            let relEnd = min(range.location + range.length - sourceStart, original.count)
            let s = segmentStart + mapPosition(relStart), e = segmentStart + mapPosition(relEnd)
            if s >= 0 && s < e && e <= builder.length {
                builder.addAttributes(styles, range: NSRange(location: s, length: e - s))
            }
        }
    }

    private static func currentFont(_ s: NSAttributedString, _ at: Int, _ base: UIFont) -> UIFont {
        (s.attribute(.font, at: at, effectiveRange: nil) as? UIFont) ?? base
    }

    static func traits(_ font: UIFont, _ trait: UIFontDescriptor.SymbolicTraits) -> UIFont {
        guard let d = font.fontDescriptor.withSymbolicTraits(font.fontDescriptor.symbolicTraits.union(trait)) else { return font }
        return UIFont(descriptor: d, size: font.pointSize)
    }

    static func monospace(_ font: UIFont) -> UIFont {
        UIFont.monospacedSystemFont(ofSize: font.pointSize, weight: .regular)
    }
}

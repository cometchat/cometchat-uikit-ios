import Foundation
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// Compose's edit prefill — `LaunchedEffect(editMessage, effectiveTextFormatters)`
/// (MC:906-1035), line for line: the text or caption through every formatter's composer
/// span (`<@uid:X>` becomes `@Name`), the message's mentioned users registered with the
/// mention state — only the first occurrence of each — and the text split into segments
/// at its fenced code blocks.
///
/// Inline markdown (`**`, `_`, `<u>`, …) loads as literal text: Compose has no
/// `fromMarkdown` (plan §3.2). Positions are UTF-16 offsets, as Kotlin's.
@MainActor
enum ComposerEditPrefill {

    /// Compose's `Regex("```(\\w*)\\n([\\s\\S]*?)\\n```")` (MC:973). Java's `\w` is ASCII.
    static let codeBlockPattern = try! NSRegularExpression(pattern: "```([a-zA-Z0-9_]*)\\n([\\s\\S]*?)\\n```")

    /// Loads `message` into `state` for editing. A message that is neither a text nor a
    /// media message loads nothing (MC:911-915).
    static func apply(_ message: BaseMessage, to state: MessageComposerInputState,
                      formatters: [any CometChatTextFormatter], disableMentions: Bool) {
        let rawText: String
        if let text = message as? TextMessage {
            rawText = text.text
        } else if let media = message as? MediaMessage {
            rawText = media.caption ?? ""
        } else {
            return
        }

        // MC:917-927 — every formatter's composer span, in order.
        var formatted = AttributedString(rawText)
        for formatter in formatters {
            formatted = formatter.prepareMessageString(message, formatted, messageBubbleAlignment: .right,
                                                       formattingType: .messageComposer)
        }
        let text = String(formatted.characters)

        // MC:929-957 — the mentioned users, at the first occurrence of their prompt.
        if !disableMentions {
            state.mentionInsertionState.clear()
            let mentionsFormatter = formatters.lazy.compactMap { $0 as? CometChatMentionsFormatter }.first
            let mentionedUsers = message.mentionedUsers
            if !mentionedUsers.isEmpty, let mentionsFormatter {
                let track = mentionsFormatter.trackingCharacter
                for user in mentionedUsers {
                    // Kotlin's string template writes a missing name as "null".
                    let promptText = "\(track)\(user.name ?? "null")"
                    let index = KotlinString.indexOf(text, promptText)
                    if index >= 0 {
                        let uid = user.uid ?? "null"
                        state.mentionInsertionState.getMentionsManager().addMention(SelectedMention(
                            id: uid, name: user.name ?? "null", promptText: promptText,
                            underlyingText: "<\(track)uid:\(uid)>",
                            spanStart: index, spanEnd: index + KotlinString.length(promptText)))
                    }
                }
            }
            state.noteMentionsChanged()
        }

        load(text, into: state.segmentController)
        state.noteChanged()
    }

    /// MC:962-1034 — alternating rich-text and code segments.
    static func load(_ text: String, into controller: SegmentComposerController) {
        controller.clear()
        let ns = text as NSString
        let matches = codeBlockPattern.matches(in: text, range: NSRange(location: 0, length: ns.length))

        guard !matches.isEmpty else {
            if let first = controller.segments.first as? ComposerSegment.Normal, !text.isEmpty {
                let length = ns.length
                first.controller.onTextChanged(text, length, length)
            }
            return
        }

        var cursor = 0
        var isFirstNormal = true
        for match in matches {
            let before = KotlinString.trim(ns.substring(with: NSRange(location: cursor,
                                                                      length: match.range.location - cursor)))
            if isFirstNormal {
                let first = controller.segments.first
                if let normal = first as? ComposerSegment.Normal, !before.isEmpty {
                    let length = KotlinString.length(before)
                    normal.controller.onTextChanged(before, length, length)
                }
                // Kotlin's `firstSeg!!` — clear() always leaves one segment.
                if let first { controller.setFocusedSegment(first.id) }
                isFirstNormal = false
            } else if !before.isEmpty {
                if let lastNormal = controller.segments.last(where: { $0 is ComposerSegment.Normal })
                    as? ComposerSegment.Normal {
                    let length = KotlinString.length(before)
                    lastNormal.controller.onTextChanged(before, length, length)
                }
            }

            if let lastNormal = controller.segments.last(where: { $0 is ComposerSegment.Normal }) {
                controller.setFocusedSegment(lastNormal.id)
            }
            controller.toggleCodeBlock()

            if let code = controller.segments.last(where: { $0 is ComposerSegment.Code }) as? ComposerSegment.Code {
                code.language = ns.substring(with: match.range(at: 1))
                code.text = ns.substring(with: match.range(at: 2))
            }
            cursor = match.range.location + match.range.length
        }

        if cursor < ns.length {
            let trailing = KotlinString.trim(ns.substring(from: cursor))
            if !trailing.isEmpty,
               let lastNormal = controller.segments.last(where: { $0 is ComposerSegment.Normal })
                as? ComposerSegment.Normal {
                let length = KotlinString.length(trailing)
                lastNormal.controller.onTextChanged(trailing, length, length)
            }
        }

        if let first = controller.segments.first { controller.focusSegment(first.id) }
    }
}

/// The few Kotlin `String` operations the connected composer needs, on UTF-16 units with
/// Kotlin's whitespace — Core's `KotlinText` is internal to Core.
enum KotlinString {

    /// Kotlin's `length`.
    static func length(_ s: String) -> Int { s.utf16.count }

    /// Kotlin's `indexOf(string)`.
    static func indexOf(_ s: String, _ needle: String) -> Int {
        let hay = Array(s.utf16), n = Array(needle.utf16)
        guard n.count <= hay.count else { return -1 }
        for i in 0...(hay.count - n.count) where hay[i..<(i + n.count)].elementsEqual(n) { return i }
        return -1
    }

    /// Kotlin's `Char.isWhitespace()` on one UTF-16 unit.
    static func isWhitespace(_ unit: UInt16) -> Bool {
        if (0x09...0x0D).contains(unit) || (0x1C...0x1F).contains(unit) { return true }
        guard let scalar = Unicode.Scalar(unit) else { return false }
        switch scalar.properties.generalCategory {
        case .spaceSeparator, .lineSeparator, .paragraphSeparator: return true
        default: return false
        }
    }

    /// Kotlin's `isBlank()`.
    static func isBlank(_ s: String) -> Bool { s.utf16.allSatisfy(isWhitespace) }

    /// Kotlin's `trim()`.
    static func trim(_ s: String) -> String {
        let units = Array(s.utf16)
        var start = 0, end = units.count
        while start < end && isWhitespace(units[start]) { start += 1 }
        while end > start && isWhitespace(units[end - 1]) { end -= 1 }
        return String(decoding: units[start..<end], as: UTF16.self)
    }
}

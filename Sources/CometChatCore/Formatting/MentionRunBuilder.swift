import Foundation

/// The half of the mentions formatter that turns matched tokens into marked runs — Android's
/// `buildStyledString` (Compose `CometChatMentionsFormatter.kt:544-592`) /
/// `buildStyledSpannable` (View `:851-1005`). Shared by `CometChatMentionsFormatter`, which
/// matches the tokens against an SDK message, and `BubbleMentions`, which takes them from a
/// `ChatMessage` the mapper already resolved — so both produce the same runs.
enum MentionRunBuilder {

    /// One token to replace: its UTF-16 range in the original text and what shows instead.
    struct Replacement {
        let start: Int
        let end: Int
        let replacement: String
        let mention: CometChatMention
        let isSelf: Bool
        let slot: MentionStyleSlot
    }

    /// The bubble slot for a run. **Android wires them crossed**: a LEFT bubble takes the
    /// `outgoingBubble…` style and a RIGHT one the `incomingBubble…` (CMF:594-604; see
    /// `MentionStyleSlot`). Only `.left` reaches the `outgoing…` slots here because the
    /// callers pass what `prepareMessageString` passes — CENTER already folded into LEFT.
    static func bubbleSlot(_ alignment: FormattingBubbleAlignment, isSelf: Bool) -> MentionStyleSlot {
        alignment == .left
            ? (isSelf ? .outgoingBubbleSelfTag : .outgoingBubbleTag)
            : (isSelf ? .incomingBubbleSelfTag : .incomingBubbleTag)
    }

    /// Replacements left to right by start — mention-all before a user mention at the same
    /// start, as Kotlin's stable sort keeps them — skipping any that overlaps the previous or
    /// runs past the end. With nothing to replace, the input comes back as it was when
    /// `keepsAttributesWithoutMentions`, else rebuilt from its plain text (CMF:436, 545).
    static func build(_ input: AttributedString, _ originalText: String, _ replacements: [Replacement],
                      keepsAttributesWithoutMentions: Bool) -> AttributedString {
        if replacements.isEmpty {
            return keepsAttributesWithoutMentions ? input : AttributedString(originalText)
        }
        let ns = originalText as NSString
        let sorted = replacements.enumerated()
            .sorted { $0.element.start != $1.element.start ? $0.element.start < $1.element.start : $0.offset < $1.offset }
            .map(\.element)
        var result = AttributedString()
        var lastEnd = 0
        for r in sorted where r.start >= lastEnd && r.end <= ns.length {
            if r.start > lastEnd {
                result += AttributedString(ns.substring(with: NSRange(location: lastEnd, length: r.start - lastEnd)))
            }
            var run = AttributedString(r.replacement)
            run[CometChatMentionAttribute.self] = r.mention
            run[CometChatSelfMentionAttribute.self] = r.isSelf
            run[CometChatMentionStyleSlotAttribute.self] = r.slot
            result += run
            lastEnd = r.end
        }
        if lastEnd < ns.length {
            result += AttributedString(ns.substring(from: lastEnd))
        }
        return result
    }
}

/// The mentions formatter's bubble output, rebuilt from a message's values.
///
/// Android formats a bubble at render time: `FormatterUtils.getFormattedText(…,
/// MESSAGE_BUBBLE, alignment, …)` runs every text formatter over the SDK message
/// (`CometChatTextBubble.kt:157-170`). The pure layer has no SDK message, so the mapper
/// resolves the mentions once — `ChatMessage.mentions`, each with the token's range in
/// `ChatMessage.text` — and this lays them out as Compose's formatter does (the `.swiftUI`
/// behaviour both toolkits use): `@` + the user's name for a user token (Kotlin prints a
/// missing name as `null`), `@` + the id for mention-all (`@all`, CMF:515), the self flag for
/// the logged-in user and for every mention-all, and the crossed bubble slot.
public enum BubbleMentions {

    /// `text` with each mention's token replaced and its run marked with
    /// `CometChatMentionAttribute`, `CometChatSelfMentionAttribute` and
    /// `CometChatMentionStyleSlotAttribute`.
    ///
    /// - Parameters:
    ///   - alignment: the bubble's side. CENTER takes the LEFT slots, as
    ///     `prepareMessageString` sends every non-RIGHT bubble to the left span (Compose
    ///     `CometChatTextFormatter.kt:64-83`).
    ///   - loggedInUserID: who "self" is; `nil` matches no user mention.
    public static func formattedText(_ text: String, mentions: [CometChatMention],
                                     alignment: FormattingBubbleAlignment,
                                     loggedInUserID: String?) -> AttributedString {
        let side: FormattingBubbleAlignment = alignment == .right ? .right : .left
        let replacements = mentions.map { mention -> MentionRunBuilder.Replacement in
            let isSelf: Bool
            let shown: String
            switch mention.target {
            case .all(let id):
                isSelf = true
                shown = id
            case .user(let uid):
                isSelf = loggedInUserID != nil && javaEquals(uid, loggedInUserID)
                if case .string(let name)? = mention.data?["name"] { shown = name } else { shown = javaString(nil) }
            }
            return MentionRunBuilder.Replacement(
                start: mention.sourceRange.lowerBound, end: mention.sourceRange.upperBound,
                replacement: "@\(shown)", mention: mention, isSelf: isSelf,
                slot: MentionRunBuilder.bubbleSlot(side, isSelf: isSelf))
        }
        return MentionRunBuilder.build(AttributedString(text), text, replacements,
                                       keepsAttributesWithoutMentions: false)
    }

    /// The user a mention points at, from the JSON the formatter stored on it — what a tap
    /// hands `onMentionClick` (Android rebuilds the `User` the same way, `User.fromJson`).
    /// `nil` for mention-all.
    public static func user(of mention: CometChatMention) -> ChatUser? {
        guard case .user(let uid) = mention.target else { return nil }
        func string(_ key: String) -> String? {
            if case .string(let v)? = mention.data?[key] { return v }
            return nil
        }
        return ChatUser(id: string("uid") ?? uid, name: string("name") ?? "",
                        avatarURL: string("avatar").flatMap(URL.init(string:)))
    }
}

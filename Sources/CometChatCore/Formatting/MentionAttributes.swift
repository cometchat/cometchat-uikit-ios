import Foundation

// What a formatter's output carries, as `AttributedString` attributes Core defines.
//
// Android builds a styled span straight away — an `AnnotatedString` `SpanStyle` in Compose
// (CMF:571-581), a `TagSpan` / `NonEditableSpan` plus colour spans in the View toolkit
// (KMF:900-904, 968-992). Core cannot choose colours or fonts, since it imports neither
// SwiftUI nor UIKit, so it marks **what** a run is and **which** of Android's eight style
// properties would style it. Each toolkit maps those marks to its own colours and fonts.

// MARK: - The mention

/// One mention, as a run of formatted text carries it.
///
/// Android keeps the same facts on its spans: Compose's `MentionReplacement` (CMF:608) and
/// the View toolkit's `SuggestionItem` inside each `TagSpan` / `NonEditableSpan`
/// (KMF:880-889, 956-965).
public struct CometChatMention: Hashable, Sendable {

    /// Who the mention points at.
    public enum Target: Hashable, Sendable {
        /// A user mention, `<@uid:X>` on the wire.
        case user(uid: String)
        /// Mention-all, `<@all:id>` on the wire; the id is `"all"` unless
        /// `setMentionAllLabel(_:_:)` changed it.
        case all(id: String)
    }

    /// Who the mention points at.
    public let target: Target

    /// The wire text the run replaced, exactly as it was matched — `<@uid:X>` or
    /// `<@all:all>`. Android's `SuggestionItem.underlyingText` (KMF:962). Serialising a
    /// formatted string puts this text back.
    public let underlyingText: String

    /// The user's JSON, when the run is a user mention; `["infoText": …]` for mention-all
    /// in a bubble; `nil` otherwise. Android's `SuggestionItem.data` on the span
    /// (KMF:812, 835, 963). A tap rebuilds the user from it, as Kotlin's `TagSpan` does.
    public let data: [String: SuggestionItem.DataValue]?

    /// Where the token sat in the text the formatter was given, in UTF-16 offsets —
    /// Android's `MentionReplacement.start` / `end` (CMF:608). It also keeps two adjacent
    /// mentions of the same user apart: `AttributedString` merges neighbouring runs whose
    /// attributes are equal, and two identical mentions would otherwise read as one.
    public let sourceRange: Range<Int>

    /// Creates a mention.
    public init(target: Target, underlyingText: String,
                data: [String: SuggestionItem.DataValue]? = nil, sourceRange: Range<Int>) {
        self.target = target
        self.underlyingText = underlyingText
        self.data = data
        self.sourceRange = sourceRange
    }

    /// The uid of a user mention; `nil` for mention-all.
    public var uid: String? {
        if case .user(let uid) = target { return uid }
        return nil
    }

    /// True for a mention-all.
    public var isMentionAll: Bool {
        if case .all = target { return true }
        return false
    }
}

/// The mention a run of formatted text is. Set on every run a mentions formatter replaced.
public enum CometChatMentionAttribute: AttributedStringKey {
    /// The mention the run is.
    public typealias Value = CometChatMention
    /// The attribute's name, `CometChatMention`.
    public static let name = "CometChatMention"
}

/// Whether the run uses Android's **self** mention style — the "you" flag.
///
/// `true` when the mentioned user is the logged-in user, **and for every mention-all**:
/// Android builds mention-all with `isSelf = true` and the self style on every surface
/// (CMF:445, 479, 515, 602; KMF:707, 750-751, 809, 1019).
public enum CometChatSelfMentionAttribute: AttributedStringKey {
    /// `true` for the self style.
    public typealias Value = Bool
    /// The attribute's name, `CometChatSelfMention`.
    public static let name = "CometChatSelfMention"
}

/// Which of Android's mention style properties styles the run. See `MentionStyleSlot`.
public enum CometChatMentionStyleSlotAttribute: AttributedStringKey {
    /// The style slot that styles the run.
    public typealias Value = MentionStyleSlot
    /// The attribute's name, `CometChatMentionStyleSlot`.
    public static let name = "CometChatMentionStyleSlot"
}

// MARK: - Style slots

/// Android's eight mention style properties (CMF:50-57; KMF:115-122), named as Android
/// names them, plus the one fallback Android applies.
///
/// Core picks the slot; the toolkit holds the style values and resolves the slot with
/// `MentionStyles`. **The bubble slots are named as Android's private properties are, and
/// Android wires them crossed:** a LEFT-aligned (incoming) bubble reads the
/// `outgoingBubble…` properties and a RIGHT-aligned one the `incomingBubble…` ones
/// (CMF:594-604; KMF:1007-1021). The public setters are crossed to match —
/// `setIncomingBubbleMentionStyle` writes `outgoingBubble…` (CMF:180-185), and the View
/// toolkit's `setIncomingBubbleMentionTextStyle` does the same (KMF:183-189) — but the plain
/// `setOutgoingBubbleTagStyle` writes `outgoingBubbleTagStyle`, which styles **incoming**
/// bubbles (CMF:137; KMF:405). Copied: toolkits map each Android setter to the slot of the
/// same name.
public enum MentionStyleSlot: Hashable, Sendable {
    /// Composer, suggestion items. Android `tagStyle`.
    case tag
    /// Composer mention-all, suggestion mention-all. Android `selfTagStyle`.
    case selfTag
    /// A self mention in the composer, or a self group-member suggestion: `selfTagStyle`
    /// if it is set, else `tagStyle` — Android's `if (isSelf && selfTagStyle != null)`
    /// (CMF:324, 495; KMF:564, 769).
    case selfTagOrTag
    /// Android `conversationTagStyle`.
    case conversationTag
    /// Android `conversationSelfTagStyle` — no fallback to `conversationTag` (CMF:461).
    case conversationSelfTag
    /// Android `outgoingBubbleTagStyle` — used for a **LEFT** bubble.
    case outgoingBubbleTag
    /// Android `outgoingBubbleSelfTagStyle` — used for a **LEFT** bubble.
    case outgoingBubbleSelfTag
    /// Android `incomingBubbleTagStyle` — used for a **RIGHT** bubble.
    case incomingBubbleTag
    /// Android `incomingBubbleSelfTagStyle` — used for a **RIGHT** bubble.
    case incomingBubbleSelfTag
}

/// The eight mention styles, generic over the toolkit's style type, so the one fallback
/// rule lives in Core. Android: the formatter's eight `PromptTextStyle?` properties.
///
/// A `nil` result means Android applies no style: Compose adds no `SpanStyle`
/// (CMF:571), and the View toolkit sets no `TagSpan`, so the mention is not tappable
/// either (KMF:879).
public struct MentionStyles<Style> {
    /// Android `tagStyle` — the ``MentionStyleSlot/tag`` slot.
    public var tag: Style?
    /// Android `selfTagStyle` — the ``MentionStyleSlot/selfTag`` slot, and the first choice
    /// for ``MentionStyleSlot/selfTagOrTag``.
    public var selfTag: Style?
    /// Android `conversationTagStyle`.
    public var conversationTag: Style?
    /// Android `conversationSelfTagStyle`.
    public var conversationSelfTag: Style?
    /// Android `outgoingBubbleTagStyle` — styles a **LEFT** (incoming) bubble.
    public var outgoingBubbleTag: Style?
    /// Android `outgoingBubbleSelfTagStyle` — styles a **LEFT** (incoming) bubble.
    public var outgoingBubbleSelfTag: Style?
    /// Android `incomingBubbleTagStyle` — styles a **RIGHT** (outgoing) bubble.
    public var incomingBubbleTag: Style?
    /// Android `incomingBubbleSelfTagStyle` — styles a **RIGHT** (outgoing) bubble.
    public var incomingBubbleSelfTag: Style?

    /// Creates the set; every style defaults to `nil`.
    public init(tag: Style? = nil, selfTag: Style? = nil,
                conversationTag: Style? = nil, conversationSelfTag: Style? = nil,
                outgoingBubbleTag: Style? = nil, outgoingBubbleSelfTag: Style? = nil,
                incomingBubbleTag: Style? = nil, incomingBubbleSelfTag: Style? = nil) {
        self.tag = tag
        self.selfTag = selfTag
        self.conversationTag = conversationTag
        self.conversationSelfTag = conversationSelfTag
        self.outgoingBubbleTag = outgoingBubbleTag
        self.outgoingBubbleSelfTag = outgoingBubbleSelfTag
        self.incomingBubbleTag = incomingBubbleTag
        self.incomingBubbleSelfTag = incomingBubbleSelfTag
    }

    /// The style for `slot`; ``MentionStyleSlot/selfTagOrTag`` falls back from ``selfTag``
    /// to ``tag``. `nil` means no style is applied.
    public subscript(slot: MentionStyleSlot) -> Style? {
        switch slot {
        case .tag: tag
        case .selfTag: selfTag
        case .selfTagOrTag: selfTag ?? tag
        case .conversationTag: conversationTag
        case .conversationSelfTag: conversationSelfTag
        case .outgoingBubbleTag: outgoingBubbleTag
        case .outgoingBubbleSelfTag: outgoingBubbleSelfTag
        case .incomingBubbleTag: incomingBubbleTag
        case .incomingBubbleSelfTag: incomingBubbleSelfTag
        }
    }
}

extension MentionStyles: Sendable where Style: Sendable {}

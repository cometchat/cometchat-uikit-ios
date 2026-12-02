import Foundation

// L1 value types. No SDK types, no UI framework.
//
// `Identifiable` + `Equatable` are load-bearing, not decoration: a list handed a
// fresh array on every update re-diffs its whole history (master plan §11.1).

public struct ChatUser: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let avatarURL: URL?
    public let isOnline: Bool
    /// Block state, both directions. Carried on the value because the Users
    /// list renders it (a blocked user shows as offline — Android rule) and a
    /// menu needs it to offer Block or Unblock. Added for `CometChatUsers`;
    /// Conversations leaves both `false`.
    public let isBlockedByMe: Bool
    public let hasBlockedMe: Bool
    /// When the user was last active — what the message header's "Last seen"
    /// line says. `nil` when the SDK does not know, which renders "Offline".
    /// Added for `CometChatMessageHeader`.
    public let lastActiveAt: Date?
    /// An AI agent rather than a person. One definition for every component —
    /// the header, the composer and the message list all switch on it
    /// (Android: `user.role == "@agentic"`).
    public let isAgentic: Bool

    public init(id: String, name: String, avatarURL: URL? = nil, isOnline: Bool = false) {
        self.init(id: id, name: name, avatarURL: avatarURL, isOnline: isOnline,
                  isBlockedByMe: false, hasBlockedMe: false, lastActiveAt: nil, isAgentic: false)
    }

    public init(id: String, name: String, avatarURL: URL? = nil, isOnline: Bool = false,
                isBlockedByMe: Bool, hasBlockedMe: Bool) {
        self.init(id: id, name: name, avatarURL: avatarURL, isOnline: isOnline,
                  isBlockedByMe: isBlockedByMe, hasBlockedMe: hasBlockedMe,
                  lastActiveAt: nil, isAgentic: false)
    }

    // Additive, not a replacement: the two initialisers above stay in the API
    // baseline untouched. Each new one requires one of the new labels, so no
    // existing call site becomes ambiguous.
    /// A user with a last-active time; the block flags and `isAgentic` default to `false`.
    public init(id: String, name: String, avatarURL: URL? = nil, isOnline: Bool = false,
                isBlockedByMe: Bool = false, hasBlockedMe: Bool = false,
                lastActiveAt: Date?, isAgentic: Bool = false) {
        self.id = id; self.name = name; self.avatarURL = avatarURL; self.isOnline = isOnline
        self.isBlockedByMe = isBlockedByMe; self.hasBlockedMe = hasBlockedMe
        self.lastActiveAt = lastActiveAt; self.isAgentic = isAgentic
    }

    /// A user marked agentic or not, with no last-active time; the block flags default to
    /// `false`.
    public init(id: String, name: String, avatarURL: URL? = nil, isOnline: Bool = false,
                isBlockedByMe: Bool = false, hasBlockedMe: Bool = false, isAgentic: Bool) {
        self.init(id: id, name: name, avatarURL: avatarURL, isOnline: isOnline,
                  isBlockedByMe: isBlockedByMe, hasBlockedMe: hasBlockedMe,
                  lastActiveAt: nil, isAgentic: isAgentic)
    }

    /// Either side has blocked the other. A blocked relationship renders as
    /// offline and receives no presence updates.
    public var isBlocked: Bool { isBlockedByMe || hasBlockedMe }
}

public struct ChatGroup: Identifiable, Equatable, Sendable {
    public enum GroupType: String, Sendable { case `public`, `private`, password }
    public let id: String
    public let name: String
    public let avatarURL: URL?
    public let type: GroupType
    /// What the message header's "12 Members" line says. `nil` when unknown,
    /// which the header renders as "0 Member" — Android's rule, copied (plan D5).
    public let membersCount: Int?
    /// Whether the logged-in user is a member. Part of what makes two rows of the groups list
    /// differ, as in Android's diff (groups adapter :244).
    public let hasJoined: Bool
    /// The logged-in user's scope in the group; `nil` when they have not joined it.
    public let scope: GroupMemberScope?
    /// The owner's uid, when the SDK sent one. The group-members list reads it.
    public let ownerUID: String?

    public init(id: String, name: String, avatarURL: URL? = nil, type: GroupType = .public) {
        self.init(id: id, name: name, avatarURL: avatarURL, type: type, membersCount: nil)
    }

    /// A group with its member count; `nil` when unknown.
    public init(id: String, name: String, avatarURL: URL? = nil, type: GroupType = .public,
                membersCount: Int?) {
        self.init(id: id, name: name, avatarURL: avatarURL, type: type,
                  membersCount: membersCount, hasJoined: false)
    }

    /// A group with the logged-in user's membership, which the groups list and the
    /// group-members list read.
    public init(id: String, name: String, avatarURL: URL? = nil, type: GroupType = .public,
                membersCount: Int?, hasJoined: Bool, scope: GroupMemberScope? = nil,
                ownerUID: String? = nil) {
        self.id = id; self.name = name; self.avatarURL = avatarURL; self.type = type
        self.membersCount = membersCount
        self.hasJoined = hasJoined; self.scope = scope; self.ownerUID = ownerUID
    }
}

/// Who is typing, not merely whether.
///
/// Android threads a `TypingIndicator?` as a **second parameter** through all
/// five view slots. We model it on the value instead: the slots stay
/// one-parameter (better SwiftUI DX) and we gain the part Android has and we
/// previously lost — the identity of the typists, which a group row needs to say
/// "Alice and Bob are typing…" rather than just "typing…". (§14.7 D2)
public struct TypingState: Equatable, Sendable {
    public let users: [ChatUser]

    public init(users: [ChatUser]) { self.users = users }

    /// Convenience for 1:1, where the typist is the conversation's counterparty
    /// and naming them would be redundant.
    public static let someone = TypingState(users: [])
}

public enum ConversationKind: Equatable, Sendable {
    case user(ChatUser)
    case group(ChatGroup)
}

/// Sender-side only. A conversation shows a receipt for *our* last message.
public enum ReceiptState: String, Equatable, Sendable, CaseIterable {
    case sending, sent, delivered, read, failed
    // The art each state draws is `art` (CometChatAsset.swift): v5's receipt images, shared by
    // both toolkits. There is deliberately no SF Symbol table beside it any more (bug bash 1, #14).
}

/// The glyph on the preview line when the last message is not plain text.
///
/// Android draws **one** glyph, chosen by `ConversationUtils.getLastMessageIcon`
/// (CU:74–95) with a strict precedence: a deleted message's tombstone first, then a thread
/// reply's, then the message's own type. A thread reply therefore shows the thread glyph
/// *instead of* its type's, not beside it.
///
/// `voiceNote` is iOS-only and predates the parity work; nothing maps to it.
public enum MessageTypeIcon: String, Equatable, Sendable, CaseIterable {
    case image, video, audio, file, poll, sticker, voiceNote, location
    /// An image whose attachment is a GIF (CU:308–315).
    case gif
    /// A deleted message, and an interactive one — Android reuses the same drawable for both
    /// (CU:77, :92).
    case deleted
    /// A reply inside a thread (CU:82).
    case thread
    /// A text message whose metadata carries a link preview (CU:293–301).
    case link
    case collaborativeDocument, collaborativeWhiteboard
    /// Call glyphs: Android picks one of six from video-ness, who started it and whether it
    /// was missed (CU:344–362).
    case callIncomingVoice, callOutgoingVoice, callMissedVoice
    case callIncomingVideo, callOutgoingVideo, callMissedVideo

    /// The SF Symbol each glyph draws, in Core so the SwiftUI row and the UIKit cell cannot
    /// show different pictures for the same message. Android's own drawables are imported
    /// with v5's art; these are the nearest system equivalents until then.
    public var symbolName: String {
        switch self {
        case .image:  return "photo"
        case .video:  return "video"
        case .audio:  return "music.note"
        case .file:   return "doc"
        case .poll:   return "chart.bar"
        case .sticker: return "face.smiling"
        case .voiceNote: return "waveform"
        case .location: return "mappin.and.ellipse"
        case .gif: return "photo.badge.plus"
        case .deleted: return "exclamationmark.bubble"
        case .thread: return "arrow.turn.up.left"
        case .link: return "link"
        case .collaborativeDocument: return "doc.text"
        case .collaborativeWhiteboard: return "pencil.and.outline"
        case .callIncomingVoice: return "phone.arrow.down.left"
        case .callOutgoingVoice: return "phone.arrow.up.right"
        case .callMissedVoice: return "phone.down"
        case .callIncomingVideo: return "video.badge.checkmark"
        case .callOutgoingVideo: return "video.fill"
        case .callMissedVideo: return "video.slash"
        }
    }
}

public struct LastMessagePreview: Equatable, Sendable {
    /// Already formatted for preview. L1 renders; it does not decide what "You: "
    /// means or how to localise it — that is L2's mapper (plan §4).
    public let text: String
    /// ``text`` with the formatter chain's marks on its runs — a mention is `@Name` carrying
    /// ``CometChatMentionAttribute``, ``CometChatSelfMentionAttribute`` and
    /// ``CometChatMentionStyleSlotAttribute`` (`.conversationTag` / `.conversationSelfTag`), and a
    /// custom formatter's own attributes ride along. Its characters are always ``text``.
    ///
    /// Core marks, it does not style: each toolkit turns the marks into its own colours, as it
    /// does for the message bubble (ENG-40716 / ENG-40717).
    public let formattedText: AttributedString
    public let messageType: MessageTypeIcon?
    public let senderPrefix: String?
    public let isDeleted: Bool

    public init(text: String, messageType: MessageTypeIcon? = nil,
                senderPrefix: String? = nil, isDeleted: Bool = false) {
        self.init(formattedText: AttributedString(text), messageType: messageType,
                  senderPrefix: senderPrefix, isDeleted: isDeleted)
    }

    /// A preview whose text the formatter chain has already run over. ``text`` is its
    /// characters.
    public init(formattedText: AttributedString, messageType: MessageTypeIcon? = nil,
                senderPrefix: String? = nil, isDeleted: Bool = false) {
        self.text = String(formattedText.characters); self.formattedText = formattedText
        self.messageType = messageType
        self.senderPrefix = senderPrefix; self.isDeleted = isDeleted
    }
}

public struct ChatConversation: Identifiable, Equatable, Sendable {
    public let id: String
    public let kind: ConversationKind
    public let title: String
    public let avatarURL: URL?
    public let lastMessage: LastMessagePreview?
    public let unreadCount: Int
    public let updatedAt: Date
    public let typing: TypingState?
    public let receipt: ReceiptState?
    public let isMuted: Bool
    /// When this conversation was pinned, or `nil` when it is not pinned. The SDK carries a
    /// `0` sentinel in `Conversation.pinnedAt`, which the mapper turns into `nil` so "pinned"
    /// is a question the row can ask without knowing about sentinels.
    public let pinnedAt: Date?
    /// Who pinned it. `"app_system"` means an administrator pinned it through the REST API,
    /// and the server refuses to let a user unpin that — so the affordance is suppressed
    /// rather than offered and then rejected (``isSystemPinned``).
    public let pinnedBy: String?

    public init(id: String, kind: ConversationKind, title: String, avatarURL: URL? = nil,
                lastMessage: LastMessagePreview? = nil, unreadCount: Int = 0,
                updatedAt: Date, typing: TypingState? = nil,
                receipt: ReceiptState? = nil, isMuted: Bool = false) {
        self.init(id: id, kind: kind, title: title, avatarURL: avatarURL,
                  lastMessage: lastMessage, unreadCount: unreadCount, updatedAt: updatedAt,
                  typing: typing, receipt: receipt, isMuted: isMuted,
                  pinnedAt: nil, pinnedBy: nil)
    }

    /// A conversation with its pin state. Additive, so every existing call site keeps
    /// compiling and the API baseline keeps the initialiser above.
    public init(id: String, kind: ConversationKind, title: String, avatarURL: URL? = nil,
                lastMessage: LastMessagePreview? = nil, unreadCount: Int = 0,
                updatedAt: Date, typing: TypingState? = nil,
                receipt: ReceiptState? = nil, isMuted: Bool = false,
                pinnedAt: Date?, pinnedBy: String? = nil) {
        self.id = id; self.kind = kind; self.title = title; self.avatarURL = avatarURL
        self.lastMessage = lastMessage; self.unreadCount = unreadCount
        self.updatedAt = updatedAt; self.typing = typing
        self.receipt = receipt; self.isMuted = isMuted
        self.pinnedAt = pinnedAt; self.pinnedBy = pinnedBy
    }

    /// Android `Conversation.isPinned`.
    public var isPinned: Bool { pinnedAt != nil }

    /// Android `Conversation.isSystemPinned`: pinned by an administrator through the REST API.
    /// The server answers `ERR_ACTION_NOT_ALLOWED` to a user unpinning one, so the menu item
    /// and the swipe action are hidden for it (CLC:329–333, K:704–708).
    public var isSystemPinned: Bool { pinnedBy == ChatConversation.systemPinnedBy }

    /// The `pinnedBy` value an administrator's pin carries.
    public static let systemPinnedBy = "app_system"

    /// Kept so every existing call site and every `hide*`-style check still reads
    /// naturally; the richer `typing` is there when a component wants names.
    public var isTyping: Bool { typing != nil }

    public var isOnline: Bool {
        if case .user(let u) = kind { return u.isOnline }
        return false
    }
    public var groupType: ChatGroup.GroupType? {
        if case .group(let g) = kind { return g.type }
        return nil
    }
}

// MARK: - The state model

/// A backfill discontinuity sits *between two conversations*, so it is a list
/// **entry**, not a state of the list (state 16 in the plan's inventory).
public enum ConversationListEntry: Identifiable, Equatable, Sendable {
    case conversation(ChatConversation)
    case gap

    public var id: String {
        switch self {
        case .conversation(let c): return c.id
        case .gap: return "__gap__"
        }
    }
    public var conversation: ChatConversation? {
        if case .conversation(let c) = self { return c }
        return nil
    }
}

public struct ConversationsError: Equatable, Sendable {
    public let message: String
    public init(_ message: String) { self.message = message }
}

/// One value, not `isLoading`/`items`/`error` flags — flags admit impossible
/// combinations, an enum makes the state inventory an exhaustive `switch`.
public enum ConversationsState: Equatable, Sendable {
    case loading
    case populated([ConversationListEntry], hasMore: Bool)
    case paginating([ConversationListEntry])
    case empty
    /// Genuinely different from `.empty` — different copy, different affordances.
    case searchEmpty(query: String)
    case error(ConversationsError)

    public var entries: [ConversationListEntry] {
        switch self {
        case .populated(let e, _), .paginating(let e): return e
        default: return []
        }
    }
}

/// Connection state **overlays** any data state — you can be reconnecting while
/// populated, paginating or empty. Modelling it as a case would multiply the
/// enum; as an overlay it stays exhaustive. Shared across all 24 components.
public enum ConnectionNotice: String, Equatable, Sendable, CaseIterable {
    case reconnecting, throttled, offline
}

public enum SelectionMode: String, Sendable, CaseIterable { case disabled, single, multiple }

public struct MenuOption: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let systemImage: String?
    public let isDestructive: Bool
    public init(id: String, title: String, systemImage: String? = nil, isDestructive: Bool = false) {
        self.id = id; self.title = title; self.systemImage = systemImage; self.isDestructive = isDestructive
    }
}

// MARK: - Render axes

/// Explicit value, NEVER a bare `#available` at the render site — otherwise the
/// fallback design is unreachable on modern hardware and rots unseen (plan §5).
public enum RenderPath: String, CaseIterable, Sendable { case glass, fallback }

public enum GlassLayer: String, Sendable { case navigation, content }

/// Glass has no intrinsic appearance; reviewing it on a blank canvas reviews
/// nothing (plan §7.6).
public enum Backdrop: String, CaseIterable, Sendable {
    case plain, denseContent, photoLight, photoDark, highChroma
}

import Foundation

// L1 value types for Search (surface.md §2.1, CometChatCore.md §1). No SDK types, no UI
// framework: the whole screen renders from these, which is what lets the Storybook show all 28
// states in plan §3 with no login.
//
// Search defines **no new row payload type**. The result rows carry `ChatConversation` and
// `ChatMessage`, which is what makes them reuse `CometChatAvatar`, `CometChatReceipts`
// and `ConversationListItem`'s metrics unchanged, and what makes `onConversationClick` /
// `onMessageClick` speak the same values the rest of the Kit does.
//
// Names never collide with `CometChatSDK`: the SDK declares nothing beginning `Search`. The
// collisions that exist run the other way — it owns `Conversation`, `BaseMessage`,
// `ConversationRequest`, `MessagesRequest`, `CometChat.MessageType` and
// `CometChat.AttachmentType` — and L2 consumers import both modules.

// MARK: - Scope

/// Which halves of the app may be searched. **Not section order**: the sections are fixed
/// Chats → Messages (surface.md §2.1).
///
/// v5's `numberOfSections` was `searchScopes.count` and the section order *was* the array's
/// order, so a v5 app could reorder the sections by passing `[.messages, .conversations]`.
/// Android's sections are fixed in XML and the scope list only gates which requests are issued;
/// Android is the behaviour authority, so iOS fixes the order. v5's own default array is already
/// Chats → Messages, so no appearance changes.
public enum SearchScope: String, CaseIterable, Sendable {
    /// The Chats half.
    case conversations
    /// The Messages half.
    case messages

    /// The default pair, Android's `listOf(MESSAGES, CONVERSATIONS)` in this Kit's section order.
    public static let all: [SearchScope] = [.conversations, .messages]
}

// MARK: - Filters

/// The family a chip belongs to. Within a family chips combine; across families they do not —
/// because selecting one collapses the rail to that family and the others stop being rendered
/// (plan §4).
public enum FilterGroup: String, CaseIterable, Sendable {
    /// `{ unread, groups }`.
    case conversation
    /// `{ photos, videos }`.
    case media
    /// `{ documents, audio }`.
    case document
    /// `{ links }` — a family of one.
    case link
}

/// One filter chip.
///
/// The raw value is the wire string, Android's spelling kept, and it is the identity the rail
/// keys on. **Chip titles are not identifiers**: v5 compared English literals to decide a chip's
/// family, which is why its rail could not be localised (register S29). v6 keys on the case and
/// localises the display.
public enum SearchFilter: String, CaseIterable, Sendable {
    /// Unread conversations.
    case unread
    /// Group conversations.
    case groups
    /// Image messages.
    case photos
    /// Video messages.
    case videos
    /// Messages carrying a link.
    case links
    /// File messages.
    case documents
    /// Audio messages.
    case audio

    /// The wire string, Android's spelling kept.
    public var value: String { rawValue }

    /// The chip's family. The rail's collapse is computed from this, in the store, so the two
    /// toolkits cannot collapse differently.
    public var group: FilterGroup {
        switch self {
        case .unread, .groups: .conversation
        case .photos, .videos: .media
        case .documents, .audio: .document
        case .links: .link
        }
    }

    /// Routes to the Messages request.
    ///
    /// Orthogonal to `group`, and deliberately so: `photos` and `documents` are both message
    /// filters and still do not combine, because the message/conversation split governs **request
    /// routing**, not selection (plan §4 rule 3).
    public var isMessageFilter: Bool {
        switch self {
        case .photos, .videos, .documents, .links, .audio: true
        case .groups, .unread: false
        }
    }

    /// Routes to the Conversations request. Every filter is exactly one of the two.
    public var isConversationFilter: Bool { !isMessageFilter }

    /// The family's members, in `defaultOrder`, for the rail's collapse.
    public static func filters(in group: FilterGroup) -> [SearchFilter] {
        defaultOrder.filter { $0.group == group }
    }

    /// The rail's order, which is **not** family order — `links` sits between the media family
    /// and the document family, exactly as v5 and Android both render it.
    ///
    /// Private on Android (`getDefaultSearchFilters()`), public on v5 (`originalFilterItems`);
    /// v5's reach wins, so it is public here.
    public static let defaultOrder: [SearchFilter] = [
        .unread, .groups, .photos, .videos, .links, .documents, .audio,
    ]
}

// MARK: - Routing

/// Which request(s) a (text × chips × scope × uid/guid) tuple produces.
public enum SearchMode: String, Sendable {
    /// Both halves, fetched concurrently.
    case both
    /// Chats only.
    case conversations
    /// Messages only.
    case messages
    /// No request at all; the state goes straight to `.empty`.
    ///
    /// Unreachable through the UI and reachable through the store, as on Android. Carried
    /// because Android exposes it.
    case none
}

// MARK: - State

/// The chrome state — five mutually exclusive cases, Android's state machine unchanged.
///
/// Three things it deliberately does not have. There is **no `.paginating`**: Android keeps the
/// state at `content` while a page is in flight, and the pagination spinner plan §7a D22 adds is
/// a separate published flag, not a sixth case. There is **no connection case**: connection state
/// is an overlay by house rule, and Search registers no connection listener. And there is **no
/// `.searchEmpty`**: the whole screen is a search, so `.empty` is the no-results state.
public enum SearchState: Equatable, Sendable {
    /// Nothing typed and no chip selected.
    case initial
    /// The first fetch. Replaces whatever was showing, so the shimmer returns on every keystroke.
    case loading
    /// Results on screen. Also the state when **one** half failed — that section is simply absent.
    case content
    /// A query or a chip is active and nothing was found.
    case empty
    /// **Both** halves failed. Android's rule, and one half failing is `.content`, not this.
    case error(CometChatError)
}

// MARK: - Results

/// The two result lists and their pagination flags — one value for Android's four flows.
///
/// `Equatable`, so an unchanged emission costs no view invalidation. The `onLoad…` callbacks are
/// raised explicitly at each publication point rather than from a `didSet` on this, because they
/// must fire on **every** emission including the empty one from `clear()`, as the Kotlin View
/// toolkit does — a `didSet` deduped by equality would swallow exactly that call.
public struct SearchResults: Equatable, Sendable {
    /// The Chats section's rows.
    public var conversations: [ChatConversation]
    /// The Messages section's rows.
    public var messages: [SearchMessageEntry]
    /// Whether another conversations page may exist.
    ///
    /// Starts `true` and becomes `false` only when a page comes back empty — Android's repository
    /// rule. So "Show More" can appear before anything is known and the last page costs one empty
    /// fetch (register S16, copied).
    public var hasMoreConversations: Bool
    /// The same for messages.
    public var hasMoreMessages: Bool

    public init(conversations: [ChatConversation] = [],
                messages: [SearchMessageEntry] = [],
                hasMoreConversations: Bool = true,
                hasMoreMessages: Bool = true) {
        self.conversations = conversations
        self.messages = messages
        self.hasMoreConversations = hasMoreConversations
        self.hasMoreMessages = hasMoreMessages
    }

    /// Whether either section has a row. `.empty` is the store's to decide; this is the question
    /// the pure layer asks when choosing between two sections and none.
    public var isEmpty: Bool { conversations.isEmpty && messages.isEmpty }
}

/// A message row's text, as the mapper decided it — plan §7a D27.
///
/// Modelled on ``LastMessagePreview``, deliberately and line for line: **L1 renders, it does not
/// decide**. The row cannot invent "3 Images", cannot know that an attachment row's date uses a
/// different format from a text row's, and cannot work out whether this search is global or
/// scoped — all of which are text decisions, and all of which belong to the one chokepoint
/// (CometChatCore.md §6.1).
///
/// `senderPrefix` is the **bare name**, never `"Priya: "`. The separator is
/// `CometChatStrings.senderPrefix(_:)`'s and the row composes it, exactly as the conversation
/// preview does — which is what keeps the fixtures carrying semantic values and keeps the
/// separator testable.
public struct SearchRowText: Equatable, Sendable {
    /// The row's title: the chat's name for a global hit, the sender's for a scoped one.
    public let title: String
    /// The row's one-line body — a caption, a count label, a file name or a type fallback.
    ///
    /// **Already formatted, as marks** (ENG-40701 / ENG-40702). A text row's body has run the
    /// formatter chain and then ``SearchMarkdown``, and a caption has had its markdown parsed, so
    /// the wire text's `**` and `[text](url)` are gone and what they meant rides on the runs:
    /// ``RichTextFormatsAttribute``, the mention attributes, ``CometChatMarkdownLinkAttribute``.
    /// Core marks and does not style — each toolkit turns the marks into its own fonts and
    /// colours, as it does for the message bubble.
    public let subtitle: AttributedString
    /// Who sent it, as a bare name. `nil` when this row shows no prefix: a contextual
    /// (uid/guid) search has none, and a text row prefixes in groups only.
    public let senderPrefix: String?
    /// **Already formatted.** Conversation and text rows use `.dayDate`; attachment rows use a
    /// relative format that is different again, and knowing which is the mapper's job.
    public let date: String
    /// What a link row displays — the preview extension's URL, else the first one the detector
    /// found. Rendered as plain, untappable text (plan §7 D8); `nil` on every other row.
    public let linkTarget: String?

    public init(title: String, subtitle: AttributedString, senderPrefix: String? = nil,
                date: String = "", linkTarget: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.senderPrefix = senderPrefix
        self.date = date
        self.linkTarget = linkTarget
    }

    /// A row whose body carries no formatting — a count label, a file name, a fallback. The
    /// string is taken as characters: nothing in it is parsed.
    public init(title: String, subtitle: String = "", senderPrefix: String? = nil,
                date: String = "", linkTarget: String? = nil) {
        self.init(title: title, subtitle: AttributedString(subtitle), senderPrefix: senderPrefix,
                  date: date, linkTarget: linkTarget)
    }
}

/// Which of the six message rows renders, and what it says.
///
/// The classification is the mapper's, never a view's: a row that switched on `messageType` plus
/// a URL regex would let the two toolkits classify differently and would duplicate the regex
/// (CometChatCore.md §6.2). So is the text — see ``SearchRowText``.
public enum SearchMessageEntry: Identifiable, Equatable, Sendable {
    /// Text, and every unmatched type — `Action`, `Card`, custom and interactive messages all
    /// land here, which is what an unrestricted type search surfaces (register S1).
    case text(ChatMessage, SearchRowText)
    /// A photo hit.
    case image(ChatMessage, SearchRowText)
    /// A video hit.
    case video(ChatMessage, SearchRowText)
    /// An audio hit.
    case audio(ChatMessage, SearchRowText)
    /// A file hit.
    case document(ChatMessage, SearchRowText)
    /// A text hit whose body matches Android's URL regex.
    case link(ChatMessage, SearchRowText)

    /// The message, whichever case.
    public var message: ChatMessage {
        switch self {
        case let .text(message, _), let .image(message, _), let .video(message, _),
             let .audio(message, _), let .document(message, _), let .link(message, _):
            message
        }
    }

    /// What the row says, whichever case.
    public var text: SearchRowText {
        switch self {
        case let .text(_, text), let .image(_, text), let .video(_, text),
             let .audio(_, text), let .document(_, text), let .link(_, text):
            text
        }
    }

    /// The message's own id — never an array index. v5 indexed a second array on tap and could
    /// open a different message (register S27); identity here makes that unreachable rather than
    /// fixed.
    public var id: MessageID { message.id }
}

// MARK: - Chips

/// The rail, as one value: which chips render and which of them render selected.
///
/// Both halves travel together because they change together — selecting a chip collapses
/// `visible` to that chip's family in the same step that adds it to `selected`. A `[Bool]`
/// parallel to the rail could not express the collapse at all.
public struct SearchChipState: Equatable, Sendable {
    /// Which chips render. Collapses to the selected family, and is restored when the last chip
    /// is deselected — plan §7 D5, where Android's permanent chip loss is overruled rather than
    /// copied.
    public var visible: [SearchFilter]
    /// Which of them render selected.
    public var selected: Set<SearchFilter>

    public init(visible: [SearchFilter] = SearchFilter.defaultOrder,
                selected: Set<SearchFilter> = []) {
        self.visible = visible
        self.selected = selected
    }

    /// Whether any filter is active — the condition that lifts the row caps and suppresses
    /// "Show More" (plan §4 rule 5).
    public var isFiltered: Bool { !selected.isEmpty }
}

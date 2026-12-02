import Foundation

// The message list's AI surfaces as values (plan §2.3; states 32–34 and 38). The store fetches and
// schedules (`message-list/store`); the pure list renders these and raises callbacks. Both
// toolkits read the rules below, so they cannot disagree about what an agent chat shows.

// MARK: - The three pinned surfaces' states

/// The conversation starter's state — Android's `ConversationStarterUIState`
/// (`chatuikit-core/…/state/ConversationStarterUIState.kt:13-42`).
public enum ConversationStarterUIState: Equatable, Sendable {
    /// Nothing requested, or the starters were cleared. Nothing is drawn.
    case idle
    /// Fetching — the panel shows its shimmer.
    case loading
    /// The starters. An empty list still counts as loaded: the panel replaces the empty state and
    /// draws nothing (android-bugs.md L116).
    case loaded([String])
    /// The fetch failed — the panel shows "Something went wrong."
    case error(CometChatError)
}

/// The smart replies' state — Android's `SmartRepliesUIState` (`SmartRepliesUIState.kt:13-42`).
public enum SmartRepliesUIState: Equatable, Sendable {
    case idle
    case loading
    /// The replies. An empty list still draws the panel's title and close button over nothing
    /// (android-bugs.md L117).
    case loaded([String])
    case error(CometChatError)
}

/// The conversation summary's state — Android's `ConversationSummaryUIState`
/// (`ConversationSummaryUIState.kt:13-42`).
public enum ConversationSummaryUIState: Equatable, Sendable {
    case idle
    case loading
    case loaded(String)
    case error(CometChatError)
}

extension ConversationStarterUIState {
    /// Anything but `.idle` draws the panel (Compose `CometChatMessageList.kt:1684-1686`).
    public var isIdle: Bool { self == .idle }
}

extension SmartRepliesUIState {
    /// Anything but `.idle` draws the panel (`CometChatMessageList.kt:2073-2074`).
    public var isIdle: Bool { self == .idle }
}

extension ConversationSummaryUIState {
    /// Anything but `.idle` draws the panel (`CometChatMessageList.kt:2043-2045`).
    public var isIdle: Bool { self == .idle }
}

// MARK: - The agent greeting (state 38)

/// What an agent chat's empty state shows — read off the agent user's `metadata`, as Compose's
/// `DefaultEmptyView` does (`MessageListHelpers.kt:146-165`). The mapper builds it from the SDK
/// `User`; the pure list takes it as a value.
public struct AgentGreeting: Equatable, Sendable {
    /// The agent's name — the avatar's initials and "Say hi to …".
    public let name: String
    public let avatarURL: URL?
    /// `metadata.greetingMessage`, `""` when absent.
    public let greetingMessage: String
    /// `metadata.introductoryMessage`, `""` when absent.
    public let introductoryMessage: String
    /// `metadata.suggestedMessages` — the chips under the greeting.
    public let suggestedMessages: [String]

    public init(name: String, avatarURL: URL? = nil, greetingMessage: String = "",
                introductoryMessage: String = "", suggestedMessages: [String] = []) {
        self.name = name; self.avatarURL = avatarURL
        self.greetingMessage = greetingMessage; self.introductoryMessage = introductoryMessage
        self.suggestedMessages = suggestedMessages
    }

    /// Android's reading of the metadata (`MessageListHelpers.kt:150-165`): `optString(key, "")`
    /// for the two messages — a number reads as its text — and the
    /// `suggestedMessages` array's entries that have a value. A missing or non-array key yields
    /// no suggestions.
    public init(name: String, avatarURL: URL? = nil, metadata: [String: Any]?) {
        func text(_ value: Any?) -> String? {
            switch value {
            case let s as String: s
            case let n as NSNumber: n.stringValue
            default: nil
            }
        }
        let suggestions = (metadata?["suggestedMessages"] as? [Any])?.compactMap(text) ?? []
        self.init(name: name, avatarURL: avatarURL,
                  greetingMessage: text(metadata?["greetingMessage"]) ?? "",
                  introductoryMessage: text(metadata?["introductoryMessage"]) ?? "",
                  suggestedMessages: suggestions)
    }
}

/// The empty state's copy — Compose's `DefaultEmptyView` (`MessageListHelpers.kt:146-179`), one
/// rule for both toolkits.
public struct MessageListEmptyCopy: Equatable, Sendable {
    public let title: String
    public let subtitle: String
    /// The agent's suggested messages; empty outside an agent chat (`:155-165`).
    public let suggestedMessages: [String]

    public init(title: String, subtitle: String, suggestedMessages: [String] = []) {
        self.title = title; self.subtitle = subtitle; self.suggestedMessages = suggestedMessages
    }

    /// - Title: the agent's greeting in an agent chat when it has one, else "No Messages Yet".
    /// - Subtitle: the agent's introduction in an agent chat when it has one, else "Say hi to
    ///   <name>" when the chat has a name, else "Start a conversation".
    ///
    /// `greeting` is read only in an agent chat; `chatName` is the user's or group's name.
    public static func resolve(chatName: String?, isAgentChat: Bool, greeting: AgentGreeting?) -> MessageListEmptyCopy {
        let agent = isAgentChat ? greeting : nil
        let name = chatName ?? agent?.name ?? ""
        let title = agent.map(\.greetingMessage).flatMap { $0.isEmpty ? nil : $0 } ?? CometChatStrings.noMessagesYet
        let subtitle: String
        if let intro = agent?.introductoryMessage, !intro.isEmpty {
            subtitle = intro
        } else if !name.isEmpty {
            subtitle = CometChatStrings.sayHiTo(name)
        } else {
            subtitle = CometChatStrings.startConversation
        }
        return MessageListEmptyCopy(title: title, subtitle: subtitle, suggestedMessages: agent?.suggestedMessages ?? [])
    }
}

// MARK: - Agent chat chrome (state 38)

/// What a row leaves out in a 1:1 chat with an AI agent (`ChatUser.isAgentic`, plan §2.3). Compose
/// decides each after the integrator's slot and the minimal-chrome rule, and before the factory's
/// (`CometChatMessageBubble.kt:493-617`), so an integrator's slot still shows and a factory's does
/// not. The long press and swipe are the list's (`MessageListItem.kt:424`,
/// `CometChatMessageList.kt:805`).
public enum AgentChatChrome {
    /// Android's `shouldShowAvatar` (`MessageListItem.kt:80-98`): never when hidden; only on
    /// incoming rows; there in a group **or an agent chat**.
    public static func showsAvatar(alignment: MessageAlignment, hideAvatar: Bool, isGroupConversation: Bool,
                                   isAgentChat: Bool) -> Bool {
        guard !hideAvatar else { return false }
        return alignment == .incoming && (isGroupConversation || isAgentChat)
    }

    /// No sender name (and no header time) on an incoming row (`CometChatMessageBubble.kt:496`).
    public static func hidesHeader(alignment: MessageAlignment, isAgentChat: Bool) -> Bool {
        isAgentChat && alignment == .incoming
    }

    /// No quote on the agent's own answers — the `agentic` category, not a stream placeholder
    /// (`CometChatMessageBubble.kt:505-509`).
    public static func hidesReply(kind: MessageKind, isAgentChat: Bool) -> Bool {
        isAgentChat && kind.category == MessageKind.aiAssistant.category
    }

    /// No "N replies" row on an **outgoing** row; an incoming one keeps it
    /// (`CometChatMessageBubble.kt:582`).
    public static func hidesThread(alignment: MessageAlignment, isAgentChat: Bool) -> Bool {
        isAgentChat && alignment == .outgoing
    }

    /// No reactions footer on any row (`CometChatMessageBubble.kt:600`).
    public static func hidesFooter(isAgentChat: Bool) -> Bool { isAgentChat }
}

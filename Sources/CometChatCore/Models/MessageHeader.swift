import Foundation

// The message header's model. Pure values, no SDK — so the pure layer can render
// every state from fixtures, and the two toolkits read one set of rules.
//
// Behaviour is Android's, per toolkit: the SwiftUI toolkit copies Compose, the
// UIKit toolkit copies the View toolkit (plans/ios-uikit-v6-messageheader §1.0).
// Where the two Android toolkits differ, the functions here are named for the one
// they copy rather than chosen by a flag.

/// What the header shows: one user or one group, plus who is typing.
public struct MessageHeaderState: Equatable, Sendable {
    public var subject: ConversationKind
    /// One typist — the latest. Android keeps a single `TypingIndicator`, so a new
    /// typist replaces the last and a group header names exactly one person.
    public var typing: TypingState?

    public init(subject: ConversationKind, typing: TypingState? = nil) {
        self.subject = subject; self.typing = typing
    }

    public var user: ChatUser? {
        if case .user(let u) = subject { return u }
        return nil
    }
    public var group: ChatGroup? {
        if case .group(let g) = subject { return g }
        return nil
    }
    /// Android's `AgentChatDetector` looks only at a user.
    public var isAgentic: Bool { user?.isAgentic ?? false }
}

/// What the subtitle says — decided once, worded by `MessageHeaderText`.
public enum HeaderSubtitle: Equatable, Sendable {
    /// 1:1 "Typing…"; a group names its one typist.
    case typing(TypingState)
    /// "AI Assistant".
    case agent
    case online
    case lastSeen(Date)
    /// The last-active time is unknown — Android's `lastActiveAt == 0`.
    case offline
    /// Always shown for a group. `hideGroupStatus` does not touch it; an unknown
    /// count is 0, because Android's count starts at 0.
    case members(Int)
    /// A blocked user, or `hideUserStatus`: Android emits no subtitle at all.
    case hidden
}

public enum HeaderSubtitleResolver {
    /// Compose's `DefaultSubtitleView`, in its order: typing, then agent, then the
    /// user's presence, then the group's count. The store never holds a typing
    /// overlay for a blocked user — Android drops those events — so typing needs
    /// no block check here.
    public static func resolve(_ state: MessageHeaderState, hideUserStatus: Bool) -> HeaderSubtitle {
        if let typing = state.typing { return .typing(typing) }
        switch state.subject {
        case .user(let user):
            if user.isAgentic { return .agent }
            if user.isBlocked || hideUserStatus { return .hidden }
            if user.isOnline { return .online }
            if let lastActive = user.lastActiveAt { return .lastSeen(lastActive) }
            return .offline
        case .group(let group):
            return .members(group.membersCount ?? 0)
        }
    }
}

/// The caller's `hide*` choices, with Compose's defaults.
public struct MessageHeaderFlags: Equatable, Sendable {
    public var hideBackIcon: Bool
    public var hideUserStatus: Bool
    /// Hides the private / password badge — not the member count.
    public var hideGroupStatus: Bool
    public var hideVideoCallButton: Bool
    public var hideVoiceCallButton: Bool
    public var hideNewChatButton: Bool
    public var hideChatHistoryButton: Bool
    public var hideMenuIcon: Bool

    public init(hideBackIcon: Bool = false, hideUserStatus: Bool = false,
                hideGroupStatus: Bool = false, hideVideoCallButton: Bool = true,
                hideVoiceCallButton: Bool = true, hideNewChatButton: Bool = true,
                hideChatHistoryButton: Bool = true, hideMenuIcon: Bool = true) {
        self.hideBackIcon = hideBackIcon; self.hideUserStatus = hideUserStatus
        self.hideGroupStatus = hideGroupStatus; self.hideVideoCallButton = hideVideoCallButton
        self.hideVoiceCallButton = hideVoiceCallButton; self.hideNewChatButton = hideNewChatButton
        self.hideChatHistoryButton = hideChatHistoryButton; self.hideMenuIcon = hideMenuIcon
    }
}

/// Which controls the SwiftUI toolkit shows.
///
/// Compose's rule, recomputed on every render. The UIKit toolkit does not use
/// this: the View toolkit applies its agentic override once and never reverts it,
/// which is state a pure function cannot hold.
public struct MessageHeaderVisibility: Equatable, Sendable {
    public var back: Bool
    public var groupBadge: Bool
    public var voiceCall: Bool
    public var videoCall: Bool
    public var newChat: Bool
    public var chatHistory: Bool
    public var menu: Bool

    /// - Parameters:
    ///   - callingEnabled: the Calls SDK is present and calling is enabled.
    ///   - callCanBeShown: a call screen can open, or the host takes the call.
    ///     Not Android's — one of the two deliberate deviations: without it a
    ///     default tap rings the other person while the caller sees nothing.
    public static func composeParity(flags: MessageHeaderFlags, state: MessageHeaderState,
                                     hasOptions: Bool, callingEnabled: Bool,
                                     callCanBeShown: Bool) -> MessageHeaderVisibility {
        let agent = state.isAgentic
        // An agent cannot be called and has no presence, so Compose forces these
        // whatever the caller passed; it forces the AI buttons on for the same reason.
        let hideVideo = agent ? true : flags.hideVideoCallButton
        let hideVoice = agent ? true : flags.hideVoiceCallButton
        let callsPossible = callingEnabled && callCanBeShown
        var badge = false
        if let group = state.group, !flags.hideGroupStatus, group.type != .public { badge = true }
        return MessageHeaderVisibility(
            back: !flags.hideBackIcon,
            groupBadge: badge,
            voiceCall: !hideVoice && callsPossible,
            videoCall: !hideVideo && callsPossible,
            newChat: !(agent ? false : flags.hideNewChatButton),
            chatHistory: !(agent ? false : flags.hideChatHistoryButton),
            // Compose needs both: the icon un-hidden AND options present. An agent
            // never shows the ⋯ — a deliberate override of Android (ENG-40950; Ashfaq
            // filed Android's as a bug), so it is hidden even when options are passed.
            menu: !agent && !flags.hideMenuIcon && hasOptions)
    }
}

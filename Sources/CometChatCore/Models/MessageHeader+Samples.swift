import Foundation

// Sample VALUES for the message header — below the pure layer for the same reason
// as Conversation+Samples: a CometChatUI file cannot import CometChatUIPreview.
//
// Semantic values only: dates, flags and counts, never "Last seen 17 minutes ago".
// A fixture that bakes in formatting cannot test formatting (traps.md). Dates are
// relative to a pinned `sampleNow`, which the gallery also renders against, so a
// relative phrase comes out the same on every run.

extension MessageHeaderState {

    /// The "now" every sample is written against — 16 Jun 2026, 14:30 UTC.
    public static let sampleNow = Date(timeIntervalSince1970: 1_781_620_200)

    public enum Sample: String, CaseIterable, Sendable {
        case userOnline, userLastSeenMinutes, userLastSeenEarlierDay, userOffline
        case userTyping, userBlocked
        case groupMembers, groupOneMember, groupUnknownCount, groupPrivate, groupPassword
        case groupTyping, agent
        case longName, cjkName, emojiName, rtlName
    }

    /// The options behind the ⋯ in states 16 and 18.
    public static let sampleOptions: [MenuOption] = [
        MenuOption(id: "search", title: "Search", systemImage: "magnifyingglass"),
        MenuOption(id: "details", title: "Details", systemImage: "info.circle"),
    ]

    public static func sample(_ sample: Sample, now: Date = sampleNow) -> MessageHeaderState {
        func user(_ id: String, _ name: String, online: Bool = false, lastActive: TimeInterval? = nil,
                  blocked: Bool = false, agent: Bool = false) -> ChatUser {
            ChatUser(id: id, name: name, avatarURL: nil, isOnline: online,
                     isBlockedByMe: blocked, hasBlockedMe: false,
                     lastActiveAt: lastActive.map { now.addingTimeInterval(-$0) }, isAgentic: agent)
        }
        func group(_ id: String, _ name: String, _ type: ChatGroup.GroupType = .public,
                   members: Int?) -> ChatGroup {
            ChatGroup(id: id, name: name, type: type, membersCount: members)
        }
        let alice = user("alice", "Alice Nguyen", online: true)
        switch sample {
        case .userOnline:             return .init(subject: .user(alice))
        case .userLastSeenMinutes:    return .init(subject: .user(user("bob", "Bob Martinez", lastActive: 17 * 60)))
        case .userLastSeenEarlierDay: return .init(subject: .user(user("carla", "Carla Souza", lastActive: 26 * 3600)))
        case .userOffline:            return .init(subject: .user(user("dan", "Dan Okafor")))
        case .userTyping:             return .init(subject: .user(alice), typing: .someone)
        case .userBlocked:            return .init(subject: .user(user("erin", "Erin Walsh", lastActive: 600, blocked: true)))
        case .groupMembers:           return .init(subject: .group(group("design", "Design Team", members: 12)))
        case .groupOneMember:         return .init(subject: .group(group("solo", "Solo Room", members: 1)))
        case .groupUnknownCount:      return .init(subject: .group(group("new", "New Group", members: nil)))
        case .groupPrivate:           return .init(subject: .group(group("leads", "Team Leads", .private, members: 5)))
        case .groupPassword:          return .init(subject: .group(group("vault", "The Vault", .password, members: 3)))
        case .groupTyping:            return .init(subject: .group(group("design", "Design Team", members: 12)),
                                                   typing: TypingState(users: [alice]))
        case .agent:                  return .init(subject: .user(user("helper", "Support Agent", agent: true)))
        case .longName:               return .init(subject: .user(user("x1", "A user name that is far longer than any header could possibly display", online: true)))
        case .cjkName:                return .init(subject: .user(user("x2", "日本語のユーザー", lastActive: 17 * 60)))
        case .emojiName:              return .init(subject: .user(user("x3", "🎉🚀🔥", online: true)))
        case .rtlName:                return .init(subject: .user(user("x4", "أحمد محمود", online: true)))
        }
    }
}

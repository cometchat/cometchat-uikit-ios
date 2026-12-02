import Foundation
import CometChatSDK

/// SDK ⇢ pure, for users. The single place `CometChatSDK.User` becomes `ChatUser`.
///
/// `ConversationMapper.map(_ u: User)` delegates here, so a presence rule
/// decided for the Users list (a blocked user is never "online") holds on the
/// conversations row too — one chokepoint, not two that can drift.
///
/// Pure functions — no session, no network — so it is unit-testable against
/// hand-built SDK objects.
public enum UserMapper {

    public static func map(_ u: CometChatSDK.User) -> ChatUser {
        let blockedByMe = u.blockedByMe
        let hasBlockedMe = u.hasBlockedMe
        return ChatUser(
            id: u.uid ?? "",
            name: u.name ?? u.uid ?? "",
            avatarURL: url(u.avatar),
            // Android: "Blocked users always show offline". Decided here rather
            // than in each row, so both toolkits agree without either knowing
            // the rule.
            isOnline: isOnline(u.status, blocked: blockedByMe || hasBlockedMe),
            isBlockedByMe: blockedByMe,
            hasBlockedMe: hasBlockedMe,
            lastActiveAt: lastActive(u.lastActiveAt),
            isAgentic: isAgentic(u.role))
    }

    /// `0` means the SDK does not know, which the message header renders as
    /// "Offline". Android's View toolkit reads a 10-digit value as seconds and
    /// anything longer as milliseconds; the same tolerance here.
    static func lastActive(_ t: Double) -> Date? {
        guard t > 0 else { return nil }
        return Date(timeIntervalSince1970: t >= 100_000_000_000 ? t / 1000 : t)
    }

    /// Android's `AgentChatDetector`: the role, compared ignoring case.
    static func isAgentic(_ role: String?) -> Bool {
        role?.caseInsensitiveCompare("@agentic") == .orderedSame
    }

    static func isOnline(_ status: CometChat.UserStatus, blocked: Bool) -> Bool {
        guard !blocked else { return false }
        return status == .online
    }

    static func url(_ s: String?) -> URL? {
        guard let s, !s.isEmpty else { return nil }
        return URL(string: s)
    }
}

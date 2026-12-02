import Foundation

/// The users list's words — one place, so both toolkits say the same thing (the mapper rule).
public enum UsersText {

    /// What a row says to VoiceOver: "Name. Online|Offline[. Blocked]". The presence is left out
    /// when the dot is hidden, so the row never speaks what it does not show. "Blocked" is the
    /// viewer's own block only: a user who blocked the viewer is just offline to them, as the
    /// row draws it — announcing it would tell the viewer what the list deliberately does not.
    public static func rowLabel(_ user: ChatUser, hideStatus: Bool) -> String {
        guard !hideStatus else { return user.name }
        var parts = [user.name, user.isOnline && !user.isBlocked ? CometChatStrings.online
                                                                 : CometChatStrings.offlineStatus]
        if user.isBlockedByMe { parts.append(CometChatStrings.blocked) }
        return parts.joined(separator: ". ")
    }
}

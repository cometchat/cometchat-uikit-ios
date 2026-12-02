import Foundation

/// What the group-members list says — one place, so the two toolkits cannot disagree. The
/// words are iOS v5's, localised in the nineteen locales v5 ships.
public enum GroupMembersText {

    public static var title: String { CometChatStrings.groupMembers }

    /// "You" for the viewer's own row, the name otherwise.
    public static func displayName(_ member: ChatGroupMember, viewerUID: String?) -> String {
        member.id == viewerUID ? CometChatStrings.composerYou : member.name
    }

    /// The scope chip's word, or `nil` for a participant, who has no chip. "Owner" for the
    /// group's owner whatever their scope.
    public static func chipText(_ member: ChatGroupMember, isOwner: Bool) -> String? {
        if isOwner { return CometChatStrings.owner }
        return member.scope == .participant ? nil : scopeName(member.scope)
    }

    /// A scope's name, localised.
    public static func scopeName(_ scope: GroupMemberScope) -> String {
        switch scope {
        case .admin:       CometChatStrings.scopeAdmin
        case .moderator:   CometChatStrings.scopeModerator
        case .participant: CometChatStrings.scopeParticipant
        }
    }

    /// The confirmation's title — "Ban Alice ?", "Kick Alice ?".
    public static func confirmTitle(_ action: GroupMemberAction, member: ChatGroupMember) -> String {
        // Android's title: the verb, the name, a space and a question mark.
        "\(actionName(action)) \(member.name) ?"
    }

    /// The confirmation's message — "Are You sure you want to ban Alice?".
    public static func confirmMessage(_ action: GroupMemberAction, member: ChatGroupMember) -> String {
        // Android's sentence, which is English in every locale there.
        "Are You sure you want to \(actionName(action).lowercased()) \(member.name)?"
    }

    /// An action's name, as its swipe action and menu item show it: "Scope", "Ban", "Kick".
    public static func actionName(_ action: GroupMemberAction) -> String {
        switch action {
        case .kick:        CometChatStrings.kick
        case .ban:         CometChatStrings.ban
        case .changeScope: CometChatStrings.v5Scope
        }
    }

    /// The text of the action message the Kit bus carries after an action, as v5 writes it:
    /// "Maya banned Alice", "Maya Kicked Alice", "Maya made Alice moderator".
    public static func eventMessage(_ action: GroupMemberAction, actor: String, member: String,
                                    scope: GroupMemberScope? = nil) -> String {
        switch action {
        case .ban:         "\(actor) banned \(member)"
        case .kick:        "\(actor) Kicked \(member)"
        case .changeScope: "\(actor) made \(member) \(scope?.rawValue ?? "")"
        }
    }

    /// What VoiceOver says for the row: the name, the chip's word, and "Selected" when it is.
    public static func rowLabel(_ member: ChatGroupMember, isOwner: Bool, viewerUID: String?,
                                isSelected: Bool) -> String {
        var parts = [displayName(member, viewerUID: viewerUID)]
        if let chip = chipText(member, isOwner: isOwner) { parts.append(chip) }
        if isSelected { parts.append(CometChatStrings.selectedState) }
        return parts.joined(separator: ", ")
    }
}

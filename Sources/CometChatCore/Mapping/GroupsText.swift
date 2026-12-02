import Foundation

/// What the groups list says about a group — one place, so the two toolkits cannot disagree.
public enum GroupsText {

    /// The row's subtitle, as iOS v5 writes it: "1 Member" for one or none, "N Members" above
    /// (v5 `CometChatGroups.swift`:444–446). A group whose count is unknown reads as 0.
    public static func members(_ count: Int?) -> String {
        let count = count ?? 0
        return "\(count) \(count <= 1 ? CometChatStrings.v5Member : CometChatStrings.v5Members)"
    }

    /// What VoiceOver says for the row: the name, the member line, and "Selected" when it is.
    ///
    /// Compose's wording (CI:275–283). The View toolkit appends the group's type and
    /// ", selected" as hard-coded English (KI:306–318); whether iOS copies unlocalised English
    /// is an open question in the ledger, so the localised form is used until it is ruled on.
    public static func rowLabel(_ group: ChatGroup, isSelected: Bool) -> String {
        var parts = [group.name, members(group.membersCount)]
        if isSelected { parts.append(CometChatStrings.selectedState) }
        return parts.joined(separator: ", ")
    }
}

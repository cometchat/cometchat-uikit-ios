import SwiftUI

/// The letter section header — Android's sticky header, in v5's look: the letter in
/// `Heading4.medium`, the highlight colour, 20 pt in (V5:470–494; V5S:166–170). The letter alone,
/// with no band behind it unless the style sets `stickyHeaderBackgroundColor` — the system's
/// own index lists (Contacts) pin a bare letter over the rows.
///
/// A `List` in `.plain` style pins section headers as the content scrolls, so this needs no
/// pinning logic of its own; it only has to look right and read right. VoiceOver gets
/// "Section A" rather than a bare letter, and the header trait so the rotor can jump between
/// groups.
public struct UserSectionHeader: View {
    private let title: String
    private let style: ResolvedUsersStyle

    init(title: String, style: ResolvedUsersStyle) {
        self.title = title; self.style = style
    }

    public var body: some View {
        Text(title)
            .font(style.stickyHeaderFont)
            .foregroundStyle(style.stickyHeaderTextColor)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 20)                               // v5: x 20 (V5:488)
            .padding(.trailing, 16)
            .padding(.vertical, 4)
            .background(style.stickyHeaderBackgroundColor)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isHeader)
            .accessibilityLabel(CometChatStrings.usersSection(title))
            .accessibilityIdentifier("cometchat.users.section.\(title)")
    }
}

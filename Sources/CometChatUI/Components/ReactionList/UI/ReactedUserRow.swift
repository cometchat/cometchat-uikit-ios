import SwiftUI

/// One reactor row: the avatar, "You" or the name with "Tap to remove" under my own, and the
/// emoji at the trailing edge.
///
/// v5's `CometChatListItem` geometry (`CometChatReactionList.swift:378-423`): 12 / 16 margins,
/// 12 between the parts, a 32 pt avatar, 2 between title and subtitle; another's row has no
/// subtitle line and its title centres. The words are ``ReactionListText``'s.
///
/// The four section slots replace their region and are consulted for every row — the subtitle
/// slot included, mine or not (Compose `ReactedUserItem.kt:140-152`).
public struct ReactedUserRow: View {
    let user: ReactedUser
    let providedStyle: ResolvedReactionListItemStyle?
    let sparseStyle: CometChatReactionListItemStyle
    let showsSeparator: Bool
    let leadingView: ((ReactedUser) -> AnyView)?
    let titleView: ((ReactedUser) -> AnyView)?
    let subtitleView: ((ReactedUser) -> AnyView)?
    let trailingView: ((ReactedUser) -> AnyView)?

    /// - Parameters:
    ///   - user: the row's reactor.
    ///   - style: the row's appearance.
    ///   - showsSeparator: draws the item separator under the row.
    ///   - leadingView, titleView, subtitleView, trailingView: replace the avatar, the name, the
    ///     line under it and the emoji.
    public init(user: ReactedUser, style: CometChatReactionListItemStyle = .init(), showsSeparator: Bool = false,
                leadingView: ((ReactedUser) -> AnyView)? = nil, titleView: ((ReactedUser) -> AnyView)? = nil,
                subtitleView: ((ReactedUser) -> AnyView)? = nil, trailingView: ((ReactedUser) -> AnyView)? = nil) {
        self.init(user: user, provided: nil, sparse: style, showsSeparator: showsSeparator,
                  leadingView: leadingView, titleView: titleView, subtitleView: subtitleView,
                  trailingView: trailingView)
    }

    init(user: ReactedUser, resolved: ResolvedReactionListItemStyle, showsSeparator: Bool,
         leadingView: ((ReactedUser) -> AnyView)?, titleView: ((ReactedUser) -> AnyView)?,
         subtitleView: ((ReactedUser) -> AnyView)?, trailingView: ((ReactedUser) -> AnyView)?) {
        self.init(user: user, provided: resolved, sparse: .init(), showsSeparator: showsSeparator,
                  leadingView: leadingView, titleView: titleView, subtitleView: subtitleView,
                  trailingView: trailingView)
    }

    private init(user: ReactedUser, provided: ResolvedReactionListItemStyle?, sparse: CometChatReactionListItemStyle,
                 showsSeparator: Bool, leadingView: ((ReactedUser) -> AnyView)?,
                 titleView: ((ReactedUser) -> AnyView)?, subtitleView: ((ReactedUser) -> AnyView)?,
                 trailingView: ((ReactedUser) -> AnyView)?) {
        self.user = user
        self.providedStyle = provided
        self.sparseStyle = sparse
        self.showsSeparator = showsSeparator
        self.leadingView = leadingView
        self.titleView = titleView
        self.subtitleView = subtitleView
        self.trailingView = trailingView
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    /// Whether an integrator view is installed — the row then stops being one element, so the
    /// slot can be found (traps.md), as the UIKit cell does.
    var hasSlots: Bool { leadingView != nil || titleView != nil || subtitleView != nil || trailingView != nil }

    public var body: some View {
        let s = providedStyle ?? ResolvedReactionListItemStyle(sparseStyle, theme: theme, colorScheme: colorScheme)
        HStack(spacing: ReactionListMetrics.rowSpacing) {
            if let leadingView {
                leadingView(user)
            } else {
                CometChatAvatar(title: user.name, url: user.avatarURL, size: s.avatarSize,
                                backgroundColor: s.avatarBackground, textColor: s.avatarTextColor,
                                font: s.avatarFont)
            }
            VStack(alignment: .leading, spacing: ReactionListMetrics.titleSpacing) {
                if let titleView {
                    titleView(user)
                } else {
                    Text(verbatim: ReactionListText.title(for: user))
                        .font(s.titleTextStyle)
                        .foregroundStyle(s.titleTextColor)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                if let subtitleView {
                    subtitleView(user)
                } else if let subtitle = ReactionListText.subtitle(for: user) {
                    Text(verbatim: subtitle)
                        .font(s.subtitleTextStyle)
                        .foregroundStyle(s.subtitleTextColor)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let trailingView {
                trailingView(user)
            } else {
                Text(verbatim: user.emoji)
                    .font(s.tailViewTextStyle)
                    .foregroundStyle(s.tailViewTextColor)
            }
        }
        .padding(.vertical, ReactionListMetrics.rowVerticalMargin)
        .padding(.horizontal, ReactionListMetrics.rowHorizontalMargin)
        .overlay(alignment: .bottom) {
            if showsSeparator {
                Rectangle()
                    .fill(s.separatorColor)
                    .frame(height: s.separatorHeight)
                    .padding(.horizontal, ReactionListMetrics.itemSeparatorInset)
            }
        }
        .contentShape(.rect)
        .modifier(RowAccessibility(user: user, combine: hasSlots))
    }
}

/// One element labelled by ``ReactionListText`` — or, with a slot installed, the children
/// combined so the slot stays findable.
private struct RowAccessibility: ViewModifier {
    let user: ReactedUser
    let combine: Bool

    func body(content: Content) -> some View {
        if combine {
            content
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("cometchat.reactionList.row.\(user.id)")
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(ReactionListText.rowAccessibilityLabel(user))
                .accessibilityIdentifier("cometchat.reactionList.row.\(user.id)")
        }
    }
}

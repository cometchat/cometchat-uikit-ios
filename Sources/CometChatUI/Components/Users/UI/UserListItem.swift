import SwiftUI

// The row. Content layer — deliberately NOT glass.
//
// The look is iOS v5's `CometChatListItem` as the users list configures it: a checkbox (when
// selecting) · a 40-pt avatar with a 14-pt presence dot · the name · optional subtitle and
// trailing slots. Insets 12 / 16 / 12 / 16, 12 between the columns, 5 between the two lines
// (v5 `CometChatListItem.swift`:109–118; `CometChatUsers.swift`:409–418) — a 64-pt row.

public struct UserListItem: View {
    private let user: ChatUser
    private let providedStyle: ResolvedUserListItemStyle?
    private let sparseStyle: UserListItemStyle
    private let isSelected: Bool
    private let hideStatusIndicator: Bool
    private let selectionMode: SelectionMode
    private let leadingView: ((ChatUser) -> AnyView)?
    private let titleView: ((ChatUser) -> AnyView)?
    private let subtitleView: ((ChatUser) -> AnyView)?
    private let trailingView: ((ChatUser) -> AnyView)?

    /// Build a row against the ambient theme with a **sparse** style whose unset properties fall
    /// back to the theme at render time.
    public init(user: ChatUser,
                style: UserListItemStyle = .init(),
                isSelected: Bool = false,
                hideStatusIndicator: Bool = false,
                selectionMode: SelectionMode = .disabled,
                leadingView: ((ChatUser) -> AnyView)? = nil,
                titleView: ((ChatUser) -> AnyView)? = nil,
                subtitleView: ((ChatUser) -> AnyView)? = nil,
                trailingView: ((ChatUser) -> AnyView)? = nil) {
        self.user = user; self.providedStyle = nil; self.sparseStyle = style
        self.isSelected = isSelected; self.hideStatusIndicator = hideStatusIndicator
        self.selectionMode = selectionMode
        self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
    }

    /// Internal fast path: `CometChatUsers` resolves the style once for the whole list.
    init(user: ChatUser, style: ResolvedUserListItemStyle,
         isSelected: Bool = false, hideStatusIndicator: Bool = false,
         selectionMode: SelectionMode = .disabled,
         leadingView: ((ChatUser) -> AnyView)? = nil,
         titleView: ((ChatUser) -> AnyView)? = nil,
         subtitleView: ((ChatUser) -> AnyView)? = nil,
         trailingView: ((ChatUser) -> AnyView)? = nil) {
        self.user = user; self.providedStyle = style; self.sparseStyle = .init()
        self.isSelected = isSelected; self.hideStatusIndicator = hideStatusIndicator
        self.selectionMode = selectionMode
        self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var style: ResolvedUserListItemStyle {
        providedStyle ?? ResolvedUserListItemStyle(
            sparseStyle, theme: theme, colorScheme: colorScheme,
            listBackground: theme.colors(for: colorScheme).background1)
    }

    private var isSelecting: Bool { selectionMode != .disabled }

    /// The checkbox symbol's point size — the groups row's, measured against the UIKit cell.
    static let checkBoxSymbolSize: CGFloat = GroupListItem.checkBoxSymbolSize

    /// The presence dot: online, and neither side has blocked the other (V5:412–418). The
    /// mapper already reads a blocked user as offline; the flags are checked again so a fixture
    /// cannot light up a blocked user.
    var showsStatus: Bool { !hideStatusIndicator && user.isOnline && !user.isBlocked }

    public var body: some View {
        let s = style
        Group {
            if dynamicTypeSize.isAccessibilitySize { stacked(s) } else { inline(s) }
        }
        .padding(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isSelecting && isSelected ? s.selectedBackgroundColor : s.backgroundColor)
        .contentShape(.rect)
        // One element: name, presence, and "Selected" when it is.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(UsersText.rowLabel(user, hideStatus: hideStatusIndicator))
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(isSelecting && isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("cometchat.users.row.\(user.id)")
    }

    private func inline(_ s: ResolvedUserListItemStyle) -> some View {
        HStack(spacing: 12) {
            checkBox(s)
            leading(s)
            VStack(alignment: .leading, spacing: 5) {
                title(s, lineLimit: 1)
                if let subtitleView { subtitleView(user) }
            }
            Spacer(minLength: 8)
            if let trailingView { trailingView(user) }
        }
    }

    /// Accessibility sizes: the name gets the full width and as many lines as it needs, and
    /// anything trailing moves below it.
    private func stacked(_ s: ResolvedUserListItemStyle) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                checkBox(s)
                leading(s)
                Spacer(minLength: 0)
            }
            title(s, lineLimit: nil)
            if let subtitleView { subtitleView(user) }
            if let trailingView { trailingView(user) }
        }
    }

    @ViewBuilder private func checkBox(_ s: ResolvedUserListItemStyle) -> some View {
        if isSelecting {
            Group {
                if let parts = s.checkBoxParts {
                    RoundedRectangle(cornerRadius: parts.cornerRadius)
                        .fill(isSelected ? s.checkBoxCheckedColor : parts.backgroundColor)
                        .overlay(RoundedRectangle(cornerRadius: parts.cornerRadius)
                            .strokeBorder(isSelected ? s.checkBoxCheckedColor : s.checkBoxStrokeColor,
                                          lineWidth: parts.strokeWidth))
                        .overlay {
                            if isSelected {
                                parts.selectIcon.resizable().scaledToFit()
                                    .foregroundStyle(parts.selectIconTint).padding(5)
                            }
                        }
                } else {
                    // v5's pair (V5S:13–16), the same glyphs in single and multiple mode — a
                    // symbol at a size, not one stretched to the box (traps.md).
                    Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                        .font(.system(size: UserListItem.checkBoxSymbolSize))
                        .foregroundStyle(isSelected ? s.checkBoxCheckedColor : s.checkBoxStrokeColor)
                }
            }
            .frame(width: s.checkBoxSize, height: s.checkBoxSize)
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder private func leading(_ s: ResolvedUserListItemStyle) -> some View {
        if let leadingView {
            leadingView(user)
        } else {
            CometChatAvatar(title: user.name, url: user.avatarURL, size: s.avatarSize,
                            backgroundColor: s.avatarBackground, textColor: s.avatarTextColor,
                            font: s.avatarFont)
                .overlay(alignment: .bottomTrailing) {
                    // v5 pins the dot to the avatar's bottom edge, one point in from its
                    // trailing edge (`CometChatListItem.swift`:193–195).
                    // The shared dot is 12 pt with its 2-pt ring stroked across the edge — 14 pt
                    // across, v5's (V5LI:193–195) — so its frame sits a point further in.
                    if showsStatus {
                        CometChatStatusIndicator(isOnline: true, ringColor: s.statusRingColor,
                                                 color: s.statusColor)
                            .padding(.trailing, 2).padding(.bottom, 1)
                    }
                }
        }
    }

    @ViewBuilder private func title(_ s: ResolvedUserListItemStyle, lineLimit: Int?) -> some View {
        if let titleView { titleView(user) } else {
            Text(user.name).font(s.titleFont).foregroundStyle(s.titleColor).lineLimit(lineLimit)
        }
    }
}

// MARK: - Previews

#Preview("User row — presence, blocked, selection") {
    VStack(spacing: 0) {
        ForEach(ChatUser.samples.prefix(5)) { UserListItem(user: $0) }
        UserListItem(user: ChatUser.samples[0], selectionMode: .multiple)
        UserListItem(user: ChatUser.samples[1], isSelected: true, selectionMode: .multiple)
    }
}

#Preview("User row — extremes, dark, AX3") {
    VStack(spacing: 0) {
        ForEach(ChatUser.sampleExtremes) { UserListItem(user: $0) }
        UserListItem(user: ChatUser.samples[0]).environment(\.dynamicTypeSize, .accessibility3)
    }
    .environment(\.colorScheme, .dark)
    .background(CometChatTheme().dark.background1)
}

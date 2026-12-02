import SwiftUI

// The row. Content layer — deliberately NOT glass.
//
// The look is iOS v5's `CometChatListItem` as the groups list configures it: a checkbox
// (when selecting) · a 40-pt avatar with the group-type badge · the name · the member line ·
// an optional trailing slot. Insets 12 / 16 / 12 / 16, 12 between the columns, 5 between the
// two lines (v5 `CometChatListItem.swift`:110–115). The words come from `GroupsText`.

public struct GroupListItem: View {
    private let group: ChatGroup
    private let providedStyle: ResolvedGroupListItemStyle?
    private let sparseStyle: GroupListItemStyle
    private let isSelected: Bool
    private let hideGroupType: Bool
    private let selectionMode: SelectionMode
    private let leadingView: ((ChatGroup) -> AnyView)?
    private let titleView: ((ChatGroup) -> AnyView)?
    private let subtitleView: ((ChatGroup) -> AnyView)?
    private let trailingView: ((ChatGroup) -> AnyView)?

    /// Build a row against the ambient theme with a **sparse** style whose unset properties
    /// fall back to the theme at render time.
    public init(group: ChatGroup,
                style: GroupListItemStyle = .init(),
                isSelected: Bool = false,
                hideGroupType: Bool = false,
                selectionMode: SelectionMode = .disabled,
                leadingView: ((ChatGroup) -> AnyView)? = nil,
                titleView: ((ChatGroup) -> AnyView)? = nil,
                subtitleView: ((ChatGroup) -> AnyView)? = nil,
                trailingView: ((ChatGroup) -> AnyView)? = nil) {
        self.group = group; self.providedStyle = nil; self.sparseStyle = style
        self.isSelected = isSelected; self.hideGroupType = hideGroupType
        self.selectionMode = selectionMode
        self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
    }

    /// Internal fast path: `CometChatGroups` resolves the style once for the whole list.
    init(group: ChatGroup, style: ResolvedGroupListItemStyle,
         isSelected: Bool = false, hideGroupType: Bool = false,
         selectionMode: SelectionMode = .disabled,
         leadingView: ((ChatGroup) -> AnyView)? = nil,
         titleView: ((ChatGroup) -> AnyView)? = nil,
         subtitleView: ((ChatGroup) -> AnyView)? = nil,
         trailingView: ((ChatGroup) -> AnyView)? = nil) {
        self.group = group; self.providedStyle = style; self.sparseStyle = .init()
        self.isSelected = isSelected; self.hideGroupType = hideGroupType
        self.selectionMode = selectionMode
        self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var style: ResolvedGroupListItemStyle {
        providedStyle ?? ResolvedGroupListItemStyle(
            sparseStyle, theme: theme, colorScheme: colorScheme,
            listBackground: theme.colors(for: colorScheme).background1)
    }

    private var isSelecting: Bool { selectionMode != .disabled }

    /// The checkbox symbol's point size — measured against the UIKit cell, which draws v5's.
    static let checkBoxSymbolSize: CGFloat = 21

    public var body: some View {
        let s = style
        Group {
            if dynamicTypeSize.isAccessibilitySize { stacked(s) } else { inline(s) }
        }
        .padding(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isSelecting && isSelected ? (s.selectedBackgroundColor ?? s.backgroundColor)
                                              : s.backgroundColor)
        .contentShape(.rect)
        // One element, with Core's label: name, member line, and "Selected" when it is.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(GroupsText.rowLabel(group, isSelected: isSelecting && isSelected))
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(isSelecting && isSelected ? [.isSelected] : [])
    }

    private func inline(_ s: ResolvedGroupListItemStyle) -> some View {
        HStack(spacing: 12) {
            checkBox(s)
            leading(s)
            VStack(alignment: .leading, spacing: 5) {
                title(s, lineLimit: 1)
                subtitle(s)
            }
            Spacer(minLength: 8)
            if let trailingView { trailingView(group) }
        }
    }

    /// Accessibility sizes: the name gets the full width and as many lines as it needs, and
    /// anything trailing moves below it.
    private func stacked(_ s: ResolvedGroupListItemStyle) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                checkBox(s)
                leading(s)
                Spacer(minLength: 0)
            }
            title(s, lineLimit: nil)
            subtitle(s)
            if let trailingView { trailingView(group) }
        }
    }

    @ViewBuilder private func checkBox(_ s: ResolvedGroupListItemStyle) -> some View {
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
                    // v5's pair (V5S:14–17), the same glyphs in single and multiple mode. A symbol
                    // at this size, not one stretched to the box: v5's image view fits the symbol
                    // with its own margins, which leaves an 18-pt glyph in the 24-pt box.
                    Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                        .font(.system(size: GroupListItem.checkBoxSymbolSize))
                        .foregroundStyle(isSelected ? s.checkBoxCheckedColor : s.checkBoxStrokeColor)
                }
            }
            .frame(width: s.checkBoxSize, height: s.checkBoxSize)
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder private func leading(_ s: ResolvedGroupListItemStyle) -> some View {
        if let leadingView {
            leadingView(group)
        } else {
            CometChatAvatar(title: group.name, url: group.avatarURL, size: s.avatarSize,
                            backgroundColor: s.avatarBackground, textColor: s.avatarTextColor,
                            font: s.avatarFont)
                .overlay(alignment: .bottomTrailing) {
                    // v5 pins the badge to the avatar's bottom edge, one point in from its
                    // trailing edge (`CometChatListItem.swift`:190–192). A public group has none.
                    if !hideGroupType { badge(s)?.padding(.trailing, 1) }
                }
        }
    }

    private func badge(_ s: ResolvedGroupListItemStyle) -> CometChatGroupTypeBadge? {
        let isPrivate = group.type == .private
        return CometChatGroupTypeBadge(
            type: group.type, size: s.badgeSize, ringWidth: s.badgeRingWidth, ringColor: s.badgeRingColor,
            discColor: isPrivate ? s.privateBadgeColor : s.passwordBadgeColor,
            glyphTint: isPrivate ? s.privateBadgeGlyphTint : s.passwordBadgeGlyphTint,
            icon: isPrivate ? s.privateBadgeIcon : s.passwordBadgeIcon)
    }

    @ViewBuilder private func title(_ s: ResolvedGroupListItemStyle, lineLimit: Int?) -> some View {
        if let titleView { titleView(group) } else {
            Text(group.name).font(s.titleFont).foregroundStyle(s.titleColor).lineLimit(lineLimit)
        }
    }

    @ViewBuilder private func subtitle(_ s: ResolvedGroupListItemStyle) -> some View {
        if let subtitleView { subtitleView(group) } else {
            Text(GroupsText.members(group.membersCount))
                .font(s.subtitleFont).foregroundStyle(s.subtitleColor).lineLimit(1)
        }
    }
}

// MARK: - Previews

#Preview("Group row — types, selection") {
    VStack(spacing: 0) {
        ForEach(ChatGroup.samples.prefix(3)) { GroupListItem(group: $0) }
        GroupListItem(group: ChatGroup.samples[0], selectionMode: .multiple)
        GroupListItem(group: ChatGroup.samples[1], isSelected: true, selectionMode: .multiple)
    }
}

#Preview("Group row — extremes, dark, AX3") {
    VStack(spacing: 0) {
        ForEach(ChatGroup.sampleExtremes) { GroupListItem(group: $0) }
        GroupListItem(group: ChatGroup.samples[0]).environment(\.dynamicTypeSize, .accessibility3)
    }
    .environment(\.colorScheme, .dark)
    .background(CometChatTheme().dark.background1)
}

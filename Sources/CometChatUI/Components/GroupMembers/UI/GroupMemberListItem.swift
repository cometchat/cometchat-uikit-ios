import SwiftUI

// The row. Content layer — deliberately NOT glass.
//
// The look is iOS v5's `CometChatListItem` as the members list configures it: a checkbox
// (when selecting) · a 40-pt avatar with the presence dot · the name, "You" on the viewer's
// own row · the scope chip. Insets 12 / 16 / 12 / 16, 12 between the columns
// (V5LI:110–115). The words come from `GroupMembersText`.

public struct GroupMemberListItem: View {
    private let member: ChatGroupMember
    private let isOwner: Bool
    private let viewerUID: String?
    private let providedStyle: ResolvedGroupMemberItemStyle?
    private let sparseStyle: CometChatGroupMembersStyle
    private let isSelected: Bool
    private let hideUserStatus: Bool
    private let selectionMode: SelectionMode
    private let leadingView: ((ChatGroupMember) -> AnyView)?
    private let titleView: ((ChatGroupMember) -> AnyView)?
    private let subtitleView: ((ChatGroupMember) -> AnyView)?
    private let tailView: ((ChatGroupMember) -> AnyView)?

    /// Build a row against the ambient theme with a **sparse** style whose unset properties
    /// fall back to the theme at render time.
    /// - Parameters:
    ///   - isOwner: whether this member owns the group — it, not the scope, makes the chip
    ///     say "Owner".
    ///   - viewerUID: the logged-in user's uid; their own row is titled "You".
    public init(member: ChatGroupMember,
                isOwner: Bool = false,
                viewerUID: String? = nil,
                style: CometChatGroupMembersStyle = .init(),
                isSelected: Bool = false,
                hideUserStatus: Bool = false,
                selectionMode: SelectionMode = .disabled,
                leadingView: ((ChatGroupMember) -> AnyView)? = nil,
                titleView: ((ChatGroupMember) -> AnyView)? = nil,
                subtitleView: ((ChatGroupMember) -> AnyView)? = nil,
                tailView: ((ChatGroupMember) -> AnyView)? = nil) {
        self.member = member; self.isOwner = isOwner; self.viewerUID = viewerUID
        self.providedStyle = nil; self.sparseStyle = style
        self.isSelected = isSelected; self.hideUserStatus = hideUserStatus
        self.selectionMode = selectionMode
        self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.tailView = tailView
    }

    /// Internal fast path: `CometChatGroupMembers` resolves the style once for the whole list.
    init(member: ChatGroupMember, isOwner: Bool, viewerUID: String?,
         style: ResolvedGroupMemberItemStyle,
         isSelected: Bool = false, hideUserStatus: Bool = false,
         selectionMode: SelectionMode = .disabled,
         leadingView: ((ChatGroupMember) -> AnyView)? = nil,
         titleView: ((ChatGroupMember) -> AnyView)? = nil,
         subtitleView: ((ChatGroupMember) -> AnyView)? = nil,
         tailView: ((ChatGroupMember) -> AnyView)? = nil) {
        self.member = member; self.isOwner = isOwner; self.viewerUID = viewerUID
        self.providedStyle = style; self.sparseStyle = .init()
        self.isSelected = isSelected; self.hideUserStatus = hideUserStatus
        self.selectionMode = selectionMode
        self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.tailView = tailView
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var style: ResolvedGroupMemberItemStyle {
        providedStyle ?? ResolvedGroupMembersStyle(sparseStyle, theme: theme, colorScheme: colorScheme,
                                                   renderPath: renderPath).item
    }

    private var isSelecting: Bool { selectionMode != .disabled }

    /// The presence dot shows for a member who is online — and not for one the user has
    /// blocked or been blocked by.
    var showsPresence: Bool {
        !hideUserStatus && member.isOnline && !member.isBlockedByMe && !member.hasBlockedMe
    }

    /// The chip. A custom tail view sits beside it and does not replace it (Android's Kotlin
    /// row).
    var chipKind: ScopeChip.Kind? {
        ScopeChip.kind(for: member, isOwner: isOwner)
    }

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
        // One element, with Core's label: the name, the chip's word, "Selected" when it is.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(GroupMembersText.rowLabel(member, isOwner: isOwner, viewerUID: viewerUID,
                                                      isSelected: isSelecting && isSelected))
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(isSelecting && isSelected ? [.isSelected] : [])
    }

    private func inline(_ s: ResolvedGroupMemberItemStyle) -> some View {
        HStack(spacing: 12) {
            checkBox(s)
            leading(s)
            VStack(alignment: .leading, spacing: 5) {
                title(s, lineLimit: 1)
                if let subtitleView { subtitleView(member) }
            }
            Spacer(minLength: 8)
            chip(s)
            if let tailView { tailView(member) }
        }
    }

    /// Accessibility sizes: the name gets the full width and as many lines as it needs, and
    /// the chip moves below it.
    private func stacked(_ s: ResolvedGroupMemberItemStyle) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                checkBox(s)
                leading(s)
                Spacer(minLength: 0)
            }
            title(s, lineLimit: nil)
            if let subtitleView { subtitleView(member) }
            chip(s)
            if let tailView { tailView(member) }
        }
    }

    @ViewBuilder private func checkBox(_ s: ResolvedGroupMemberItemStyle) -> some View {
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
                    // v5's pair (V5S:30–32), at the size the groups row measured against v5.
                    Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                        .font(.system(size: GroupListItem.checkBoxSymbolSize))
                        .foregroundStyle(isSelected ? s.checkBoxCheckedColor : s.checkBoxStrokeColor)
                }
            }
            .frame(width: s.checkBoxSize, height: s.checkBoxSize)
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder private func leading(_ s: ResolvedGroupMemberItemStyle) -> some View {
        if let leadingView {
            leadingView(member)
        } else {
            CometChatAvatar(title: member.name, url: member.avatarURL, size: s.avatarSize,
                            backgroundColor: s.avatarBackground, textColor: s.avatarTextColor,
                            font: s.avatarFont)
                .overlay(alignment: .bottomTrailing) {
                    // v5 pins the dot to the avatar's bottom edge, one point in from its
                    // trailing edge (V5LI:190–192).
                    if showsPresence {
                        Circle().fill(s.statusColor)
                            .frame(width: s.statusSize, height: s.statusSize)
                            .overlay(Circle().strokeBorder(s.statusRingColor, lineWidth: s.statusRingWidth))
                            .padding(.trailing, 1)
                            .accessibilityHidden(true)
                    }
                }
        }
    }

    @ViewBuilder private func title(_ s: ResolvedGroupMemberItemStyle, lineLimit: Int?) -> some View {
        if let titleView { titleView(member) } else {
            Text(GroupMembersText.displayName(member, viewerUID: viewerUID))
                .font(s.titleFont).foregroundStyle(s.titleColor).lineLimit(lineLimit)
        }
    }

    @ViewBuilder private func chip(_ s: ResolvedGroupMemberItemStyle) -> some View {
        if let kind = chipKind, let text = GroupMembersText.chipText(member, isOwner: isOwner) {
            // The chip keeps its width and the name takes what is left, as the UIKit row's
            // tail does — without this the two share the row and the name truncates early.
            ScopeChip(text: text, kind: kind, style: s.chip)
                .fixedSize()
                .layoutPriority(1)
        }
    }
}

/// v5's `UsersShimmerView` as the members list shows it: five rows, each a 40-pt disc and one
/// 160 × 22 bar (V5:70–72). The XML toolkit shows thirty; the look and the count are v5's.
struct GroupMembersShimmer: View {
    let surface: Color
    static let rowCount = 5

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<Self.rowCount, id: \.self) { _ in
                HStack(spacing: 12) {
                    Circle().fill(surface).frame(width: 40, height: 40)
                    RoundedRectangle(cornerRadius: 11).fill(surface).frame(width: 160, height: 22)
                    Spacer(minLength: 0)
                }
                .padding(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
            }
        }
        // The zero minimum is load-bearing, as on the groups shimmer: without it a short
        // container centres the overflow up under the bar.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.audioLoadingAccessibility)
        .accessibilityIdentifier("cometchat.groupmembers.shimmer")
    }
}

// MARK: - Previews

#Preview("Member rows — chips, presence, selection") {
    VStack(spacing: 0) {
        ForEach(ChatGroupMember.samples) {
            GroupMemberListItem(member: $0, isOwner: $0.id == ChatGroupMember.sampleOwnerID,
                                viewerUID: ChatGroupMember.sampleViewerID)
        }
        GroupMemberListItem(member: ChatGroupMember.samples[1], isSelected: true, selectionMode: .multiple)
    }
}
